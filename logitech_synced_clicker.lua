-- Logitech G HUB / Logitech Gaming Software synced clicker
--
-- Legitimate desktop automation helper. This is not a stealth/evasion script.
-- G HUB/LGS Lua normally runs from the active Logitech software profile on the PC;
-- it is generally not stored as standalone Lua inside the mouse onboard memory.
--
-- Setup:
--   1. In G HUB, open the target mouse profile > Scripting.
--   2. Paste this file into the script editor.
--   3. Set START_UTC below to the shared UTC time.
--   4. Save the script, put the cursor where it should click, then press the
--      mouse button number in START_BUTTON.
--   5. Hold or press the mouse button number in STOP_BUTTON to stop.
--
-- Logitech Lua can react to mouse/profile/G-key events, but it cannot listen for
-- normal keyboard keys like [ and ] from a mouse script. If you want bracket-like
-- controls, assign two physical mouse buttons in G HUB and put their button
-- numbers below.

-- ===== USER SETTINGS =====
local START_UTC = "2026-07-22T10:30:00Z" -- edit this for each synchronized run
local INTERVAL_MS = 6000                    -- keep this 6000; do not use it for offset
local LOCAL_OFFSET_MS = -250                -- negative=click earlier; use -250 or -500 if you need to lead
local CLICK_COUNT = 0                       -- 0 = unlimited
local CLICK_BUTTON = 1                      -- 1=left, 2=middle, 3=right
local CLICK_HOLD_MS = 25                    -- button down time per click
local START_BUTTON = 4                      -- G305 rear/back side button: start
local STOP_BUTTON = 5                       -- G305 front/forward side button: stop/cancel
local CALIBRATION_TIMEOUT_MS = 1200         -- wait briefly for UTC second boundary for better sync
local STOP_COOLDOWN_MS = 2000              -- ignore accidental restart presses after stopping
local COUNTDOWN_LOG_MS = 5000              -- log while waiting so it doesn't look frozen
-- =========================

local running = false
local start_button_can_stop = false
local poll_stop_logged = false
local event_stop_requested = false
local ignore_start_until_ms = 0
local SCRIPT_VERSION = "g305-offset-calibrated-v6"

local function log(fmt, ...)
    OutputLogMessage("[synced-clicker] " .. string.format(fmt, ...) .. "\n")
end

local function parse_start_utc(value)
    local y, mo, d, h, mi, s = string.match(
        value,
        "^(%d%d%d%d)%-(%d%d)%-(%d%d)T(%d%d):(%d%d):(%d%d)Z$"
    )
    if not y then
        return nil, "START_UTC must look like 2026-07-22T10:30:00Z"
    end
    return tonumber(y), tonumber(mo), tonumber(d), tonumber(h), tonumber(mi), tonumber(s)
end

-- Howard Hinnant-style civil date to Unix days, works without os.time/timezone APIs.
local function days_from_civil(y, m, d)
    if m <= 2 then
        y = y - 1
    end
    local era
    if y >= 0 then
        era = math.floor(y / 400)
    else
        era = math.floor((y - 399) / 400)
    end
    local yoe = y - era * 400
    local mp = m + (m > 2 and -3 or 9)
    local doy = math.floor((153 * mp + 2) / 5) + d - 1
    local doe = yoe * 365 + math.floor(yoe / 4) - math.floor(yoe / 100) + doy
    return era * 146097 + doe - 719468
end

local function epoch_from_utc_parts(y, m, d, h, mi, s)
    return days_from_civil(y, m, d) * 86400 + h * 3600 + mi * 60 + s
end

local function epoch_from_iso_utc(value)
    local y, m, d, h, mi, s_or_err = parse_start_utc(value)
    if not y then
        return nil, m
    end
    return epoch_from_utc_parts(y, m, d, h, mi, s_or_err)
end

local function current_utc_epoch_second()
    -- Logitech's GetDate follows strftime-style formatting. The leading ! requests UTC.
    local stamp = GetDate("!%Y-%m-%dT%H:%M:%SZ")
    local y, m, d, h, mi, s = parse_start_utc(stamp)
    if not y then
        return nil, "Could not read UTC time from GetDate: " .. tostring(stamp)
    end
    return epoch_from_utc_parts(y, m, d, h, mi, s)
end

local function stop_requested()
    if event_stop_requested then
        if not poll_stop_logged then
            log("Stop acknowledged from button event.")
            poll_stop_logged = true
        end
        return true
    end

    local stop_button_down = IsMouseButtonPressed(STOP_BUTTON)
    local start_button_down = start_button_can_stop and IsMouseButtonPressed(START_BUTTON)

    if stop_button_down or start_button_down then
        if not poll_stop_logged then
            if stop_button_down then
                log("Stop held/polled on mouse button %d.", STOP_BUTTON)
            else
                log("Stop held/polled on start mouse button %d.", START_BUTTON)
            end
            poll_stop_logged = true
        end
        return true
    end

    return false
end

local function wait_for_start_button_release()
    -- OnEvent runs this schedule synchronously, so a second button-press event
    -- may not interrupt it. We therefore poll physical button state instead.
    -- Wait for the original start press to be released before allowing that same
    -- button to act as an emergency stop.
    local deadline = GetRunningTime() + 1000
    while IsMouseButtonPressed(START_BUTTON) and GetRunningTime() < deadline do
        Sleep(10)
    end
    start_button_can_stop = true
end

local function request_stop(source)
    event_stop_requested = true
    running = false
    start_button_can_stop = false
    ignore_start_until_ms = GetRunningTime() + STOP_COOLDOWN_MS
    log(
        "Stop requested by %s. Ignoring new start presses for %.1f seconds.",
        source,
        STOP_COOLDOWN_MS / 1000
    )
end

local function calibrate_utc_boundary()
    -- For sub-second sync, wait briefly for the UTC second shown by GetDate() to
    -- tick over, then pair that exact second with GetRunningTime(). This avoids
    -- the 0-999 ms uncertainty from simply reading UTC once. If it cannot see a
    -- boundary quickly, it falls back instead of hanging.
    local start_epoch, err = current_utc_epoch_second()
    if not start_epoch then
        return nil, err
    end

    local deadline = GetRunningTime() + CALIBRATION_TIMEOUT_MS
    while GetRunningTime() < deadline do
        Sleep(5)
        if stop_requested() then
            return nil, "cancelled during UTC calibration"
        end

        local epoch = current_utc_epoch_second()
        if epoch and epoch ~= start_epoch then
            local runtime_ms = GetRunningTime()
            log("UTC boundary calibrated after %d ms.", runtime_ms - (deadline - CALIBRATION_TIMEOUT_MS))
            return epoch, runtime_ms
        end
    end

    log("UTC boundary not seen within %d ms; using one-shot UTC read fallback.", CALIBRATION_TIMEOUT_MS)
    return start_epoch, GetRunningTime()
end

local function wait_until_runtime_ms(target_ms)
    local next_countdown_log_ms = GetRunningTime()

    while running do
        if stop_requested() then
            running = false
            return false
        end

        local now_ms = GetRunningTime()
        local remaining = target_ms - now_ms
        if remaining <= 0 then
            return true
        end

        if now_ms >= next_countdown_log_ms then
            log(
                "Waiting %.1f seconds until next click. Press start button %d again only if you want to stop.",
                remaining / 1000,
                START_BUTTON
            )
            next_countdown_log_ms = now_ms + COUNTDOWN_LOG_MS
        end

        if remaining > 25 then
            Sleep(10)
        elseif remaining > 10 then
            Sleep(3)
        else
            Sleep(1)
        end
    end
    return false
end

local function click_once()
    PressMouseButton(CLICK_BUTTON)
    Sleep(CLICK_HOLD_MS)
    ReleaseMouseButton(CLICK_BUTTON)
end

local function run_schedule()
    start_button_can_stop = false
    poll_stop_logged = false
    event_stop_requested = false
    wait_for_start_button_release()

    local start_epoch, err = epoch_from_iso_utc(START_UTC)
    if not start_epoch then
        log("ERROR: %s", err)
        running = false
        start_button_can_stop = false
        poll_stop_logged = false
        event_stop_requested = false
        return
    end

    log("Syncing to Windows UTC clock...")
    local now_epoch, now_runtime_ms = calibrate_utc_boundary()
    if not now_epoch then
        log("ERROR: %s", now_runtime_ms)
        running = false
        start_button_can_stop = false
        poll_stop_logged = false
        event_stop_requested = false
        return
    end

    local seconds_until_start = start_epoch - now_epoch
    if seconds_until_start <= 0 then
        log("ERROR: START_UTC has already passed: %s", START_UTC)
        running = false
        start_button_can_stop = false
        poll_stop_logged = false
        event_stop_requested = false
        return
    end

    local first_click_runtime_ms = now_runtime_ms + seconds_until_start * 1000 + LOCAL_OFFSET_MS
    local adjusted_delay_ms = first_click_runtime_ms - GetRunningTime()
    log("Armed. Shared start=%s, local offset=%d ms, first click in about %.2f seconds.", START_UTC, LOCAL_OFFSET_MS, adjusted_delay_ms / 1000)
    log("Do not press start button %d again while waiting unless you want to cancel/stop.", START_BUTTON)
    log("Interval=%d ms, click button=%d, count=%d. Hold side button %d or %d to stop.", INTERVAL_MS, CLICK_BUTTON, CLICK_COUNT, STOP_BUTTON, START_BUTTON)

    local click_number = 0
    while running and (CLICK_COUNT == 0 or click_number < CLICK_COUNT) do
        local target_ms = first_click_runtime_ms + click_number * INTERVAL_MS
        if not wait_until_runtime_ms(target_ms) then
            break
        end
        click_once()
        click_number = click_number + 1
        log("Click %d at runtime %d ms", click_number, GetRunningTime())
    end

    running = false
    start_button_can_stop = false
    poll_stop_logged = false
    event_stop_requested = false
    log("Stopped after %d click(s).", click_number)
end

function OnEvent(event, arg)
    if event == "MOUSE_BUTTON_PRESSED" and arg ~= CLICK_BUTTON then
        log("Mouse button pressed: %d", arg)
    end

    if event == "PROFILE_ACTIVATED" then
        EnablePrimaryMouseButtonEvents(true)
        running = false
        start_button_can_stop = false
        poll_stop_logged = false
        event_stop_requested = false
        ignore_start_until_ms = 0
        log("Profile activated. Script version %s. Edit START_UTC, then press mouse button %d to start.", SCRIPT_VERSION, START_BUTTON)
    elseif event == "PROFILE_DEACTIVATED" then
        running = false
        start_button_can_stop = false
        poll_stop_logged = false
        event_stop_requested = false
    elseif event == "MOUSE_BUTTON_PRESSED" and arg == START_BUTTON then
        local now_ms = GetRunningTime()
        if running then
            request_stop("start/toggle button")
        elseif now_ms < ignore_start_until_ms then
            log("Ignoring start button during %.1f second stop cooldown.", (ignore_start_until_ms - now_ms) / 1000)
        else
            running = true
            run_schedule()
        end
    elseif event == "MOUSE_BUTTON_PRESSED" and arg == STOP_BUTTON then
        request_stop("stop button")
    end
end
