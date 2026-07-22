# Synced Mouse Clicker

A small Windows tool that lets two people start clicking at the same shared UTC
time. It clicks every 6 seconds by default.

There are two ways to run it:

- **Python app** — easiest if you just want to double-click a `.bat` file.
- **Logitech G HUB/LGS Lua script** — use this if you want the clicking done from
  a Logitech mouse profile script.

## Important before you start

Both people should sync their Windows clocks first:

1. Open **Settings > Time & language > Date & time**.
2. Turn on **Set time automatically**.
3. Click **Sync now**.

The shared start time is always UTC and looks like this:

```text
2026-07-22T10:30:00Z
```

## Option A: Python app install

Do this on both computers if using the Python version.

1. Download this repository using **Code > Download ZIP**.
2. Extract the ZIP somewhere easy, such as Desktop.
3. Install **Python for Windows** from:

   <https://www.python.org/downloads/windows/>

4. During Python installation, tick **Add python.exe to PATH**.
5. Double-click `install.bat`.
6. If installation finishes successfully, you are ready.

### Start the Python app

1. One person double-clicks `generate_start.bat`.
2. Send the displayed timestamp to the other person.
3. Both people double-click `start_clicker.bat`.
4. Paste the same timestamp into the window.
5. Put the mouse over the target before the countdown ends.

The Python app uses the Windows `SendInput` backend by default because it is more
compatible with some apps than PyAutoGUI-only clicking.

If you need the old PyAutoGUI behavior, run this manually:

```bat
py synced_clicker.py --start "2026-07-22T10:30:00Z" --interval 6 --backend pyautogui
```

## Option B: Logitech G HUB / LGS Lua script install

Use this if you want to run the clicker from a Logitech mouse profile.

1. Install **Logitech G HUB** or **Logitech Gaming Software**.
2. Open your mouse profile.
3. Open the profile's **Scripting** editor.
4. Open `logitech_synced_clicker.lua` from this folder.
5. Copy the whole file into the Logitech scripting editor.
6. Save the profile/script.
7. After saving, the Logitech log should show the script version, for example
   `Script version g305-offset-calibrated-v6`. If you still see old text like
   `Hold button 5 to stop`, `g305-stop-poll-v2`, `g305-stop-toggle-v3`, `g305-no-calibration-wait-v4`, or `g305-countdown-v5`, G HUB is still running an older pasted copy.

Note: Logitech Lua scripts normally run from G HUB/LGS on the PC while that
profile is active. They are usually not saved as standalone Lua inside the
mouse's onboard memory.

### Start the Logitech Lua script

For each synchronized run:

1. One person double-clicks `generate_start.bat` to create a timestamp.
2. Send the timestamp to the other person.
3. In Logitech's script editor, change this line near the top:

   ```lua
   local START_UTC = "2026-07-22T10:30:00Z"
   ```

4. Replace it with the shared timestamp.
5. Keep this line at `6000` unless both players agree to a different repeat rate:

   ```lua
   local INTERVAL_MS = 6000
   ```

   Do **not** use `5750` to make one person early. That changes every repeat and
   creates drift. Use `LOCAL_OFFSET_MS` instead:

   ```lua
   local LOCAL_OFFSET_MS = -250 -- you click 0.25 seconds earlier
   local LOCAL_OFFSET_MS = -500 -- you click 0.5 seconds earlier
   local LOCAL_OFFSET_MS = 0    -- no offset
   ```

   Negative numbers click earlier. Positive numbers click later. Your friend can
   usually leave `LOCAL_OFFSET_MS = 0`.
6. Save the Logitech script/profile.
7. Put the mouse over the target.
8. Press the configured **START_BUTTON** mouse button to start.
9. Wait for the countdown to finish. If it says `first click in about 27.00 seconds`,
   do not press the start button again during those 27 seconds — pressing it again
   cancels/stops the waiting run.
10. To stop, **hold either G305 side button for a moment**. The script polls the
    physical side buttons while it is waiting for the next click.

Default Logitech G305 side buttons:

```lua
local START_BUTTON = 4 -- rear/back side button
local STOP_BUTTON = 5  -- front/forward side button
```

If they feel backwards, swap the numbers:

```lua
local START_BUTTON = 5
local STOP_BUTTON = 4
```

Change those numbers in the Lua file if your mouse buttons are mapped
differently.

Important Logitech limitation: G HUB/LGS mouse Lua scripts cannot listen for
normal keyboard keys like `[` and `]` directly. If you want those symbols as your
physical controls, map two mouse buttons in G HUB however you like, then set
`START_BUTTON` and `STOP_BUTTON` to those physical mouse button numbers.

Logitech Lua note: while the schedule is running, G HUB may not deliver a second
button-press event until the script returns. For that reason the script checks
`IsMouseButtonPressed()` every few milliseconds. If a quick tap does not stop it,
hold either side button briefly.

## Stop

Python app:

- Double-click `stop_clicker.bat`, or
- Press **Ctrl+C** in the clicker window, or
- Move the mouse quickly to the top-left corner of the screen.

Logitech Lua script:

- Hold either G305 side button briefly, or
- Deactivate/switch the Logitech profile.

## Testing

Before using it on the real target, test with something simple:

1. Open Notepad.
2. Put the mouse over the Notepad text area.
3. Start the clicker with a short future timestamp.
4. Confirm the clicks register.

If clicks work in Notepad but not in another app, the other app may need the
clicker/G HUB to be run as Administrator, or it may not accept normal automated
Windows mouse input.

## Timing note

Keep `INTERVAL_MS = 6000` on both computers if the repeat should be every 6
seconds. If one computer needs to click slightly earlier/later than the other,
change only `LOCAL_OFFSET_MS` on that computer:

```lua
local LOCAL_OFFSET_MS = -250 -- 0.25 seconds earlier
local LOCAL_OFFSET_MS = -500 -- 0.5 seconds earlier
local LOCAL_OFFSET_MS = 0    -- no offset
```

Changing the interval to `5750` is not the same as a 0.25 second offset. It makes
each repeat 250 ms shorter, so after 4 repeats that computer is already 1 full
second ahead.

The clicks should be close when both Windows clocks are synchronized, but exact
mathematical simultaneity cannot be guaranteed because each computer processes
mouse input independently.

## Developer check for the Lua file

Lua is not required for normal Logitech use, but if you want to syntax-check the
script locally:

```bat
lua -v
luac -p logitech_synced_clicker.lua
```
