from __future__ import annotations

import argparse
import ctypes
import datetime as dt
import math
from pathlib import Path
import sys
import time

import pyautogui


STOP_FILE = Path(__file__).with_name("stop.flag")


MOUSEEVENTF_LEFTDOWN = 0x0002
MOUSEEVENTF_LEFTUP = 0x0004
MOUSEEVENTF_RIGHTDOWN = 0x0008
MOUSEEVENTF_RIGHTUP = 0x0010
MOUSEEVENTF_MIDDLEDOWN = 0x0020
MOUSEEVENTF_MIDDLEUP = 0x0040
INPUT_MOUSE = 0
USER32 = ctypes.WinDLL("user32", use_last_error=True) if sys.platform == "win32" else None


class MOUSEINPUT(ctypes.Structure):
    _fields_ = [
        ("dx", ctypes.c_long),
        ("dy", ctypes.c_long),
        ("mouseData", ctypes.c_ulong),
        ("dwFlags", ctypes.c_ulong),
        ("time", ctypes.c_ulong),
        ("dwExtraInfo", ctypes.POINTER(ctypes.c_ulong)),
    ]


class INPUT_UNION(ctypes.Union):
    _fields_ = [("mi", MOUSEINPUT)]


class INPUT(ctypes.Structure):
    _fields_ = [("type", ctypes.c_ulong), ("union", INPUT_UNION)]


BUTTON_FLAGS = {
    "left": (MOUSEEVENTF_LEFTDOWN, MOUSEEVENTF_LEFTUP),
    "middle": (MOUSEEVENTF_MIDDLEDOWN, MOUSEEVENTF_MIDDLEUP),
    "right": (MOUSEEVENTF_RIGHTDOWN, MOUSEEVENTF_RIGHTUP),
}


def _send_mouse_flag(flag: int) -> None:
    extra = ctypes.c_ulong(0)
    event = INPUT(
        type=INPUT_MOUSE,
        union=INPUT_UNION(
            mi=MOUSEINPUT(0, 0, 0, flag, 0, ctypes.pointer(extra))
        ),
    )
    sent = USER32.SendInput(1, ctypes.byref(event), ctypes.sizeof(event))
    if sent != 1:
        raise ctypes.WinError(ctypes.get_last_error())


def sendinput_click(x: int | None, y: int | None, button: str) -> None:
    """Click using Windows SendInput, which some apps accept better than PyAutoGUI."""
    if sys.platform != "win32":
        raise RuntimeError("The SendInput backend is only available on Windows.")
    if x is not None and y is not None:
        if not USER32.SetCursorPos(x, y):
            raise ctypes.WinError(ctypes.get_last_error())
    down_flag, up_flag = BUTTON_FLAGS[button]
    _send_mouse_flag(down_flag)
    _send_mouse_flag(up_flag)


def perform_click(backend: str, x: int | None, y: int | None, button: str) -> None:
    if backend == "sendinput":
        # Preserve PyAutoGUI's corner failsafe even when using the Win32 backend.
        if pyautogui.position() == (0, 0):
            raise pyautogui.FailSafeException
        sendinput_click(x, y, button)
    elif backend == "pyautogui":
        if x is None:
            pyautogui.click(button=button)
        else:
            pyautogui.click(x=x, y=y, button=button)
    else:
        raise ValueError(f"Unknown click backend: {backend}")


def generate_start_time(minimum_seconds_ahead: int) -> str:
    """Return a whole-second UTC timestamp the requested time in the future."""
    start_epoch = math.ceil(time.time()) + minimum_seconds_ahead
    start_datetime = dt.datetime.fromtimestamp(start_epoch, tz=dt.timezone.utc)
    return start_datetime.isoformat().replace("+00:00", "Z")


def parse_start_time(value: str) -> float:
    """Convert an ISO timestamp or Unix timestamp to epoch seconds."""
    value = value.strip()
    try:
        return float(value)
    except ValueError:
        pass

    try:
        parsed = dt.datetime.fromisoformat(value.replace("Z", "+00:00"))
    except ValueError as error:
        raise ValueError("Start time must look like 2026-07-22T10:30:00Z") from error

    if parsed.tzinfo is None:
        raise ValueError("The start time must include a timezone, preferably Z.")
    return parsed.timestamp()


def precise_wait(target: float) -> None:
    """Sleep efficiently, then wait more tightly for the final milliseconds."""
    while True:
        remaining = target - time.perf_counter()
        if remaining <= 0:
            return
        if remaining > 0.020:
            time.sleep(remaining - 0.010)
        elif remaining > 0.002:
            time.sleep(0.001)


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Synchronize recurring mouse clicks using a shared UTC time."
    )
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument(
        "--generate-start",
        type=int,
        metavar="SECONDS",
        help="Generate a whole-second start time this many seconds away.",
    )
    mode.add_argument(
        "--start", help="Shared UTC start time, such as 2026-07-22T10:30:00Z."
    )
    parser.add_argument("--interval", type=float, default=6.0)
    parser.add_argument("--x", type=int, help="Optional screen X coordinate.")
    parser.add_argument("--y", type=int, help="Optional screen Y coordinate.")
    parser.add_argument(
        "--button", choices=["left", "middle", "right"], default="left"
    )
    parser.add_argument(
        "--backend",
        choices=["sendinput", "pyautogui"],
        default="sendinput",
        help="Mouse input backend. SendInput is the Windows default; pyautogui is the old behavior.",
    )
    parser.add_argument(
        "--count", type=int, default=0, help="Number of clicks; 0 means unlimited."
    )
    args = parser.parse_args()

    if args.generate_start is not None:
        if args.generate_start < 10:
            parser.error("--generate-start should be at least 10 seconds.")
        shared_start = generate_start_time(args.generate_start)
        print("\nSend this start time to the other person:\n")
        print(shared_start)
        print("\nBoth people run:")
        print(
            f'py synced_clicker.py --start "{shared_start}" --interval 6 --backend sendinput'
        )
        return

    if (args.x is None) != (args.y is None):
        parser.error("Provide both --x and --y, or neither.")
    if args.interval <= 0:
        parser.error("--interval must be greater than zero.")
    if args.count < 0:
        parser.error("--count cannot be negative.")

    try:
        start_epoch = parse_start_time(args.start)
    except ValueError as error:
        parser.error(str(error))

    seconds_until_start = start_epoch - time.time()
    if seconds_until_start <= 0:
        parser.error("That start time has already passed.")

    start_counter = time.perf_counter() + seconds_until_start
    STOP_FILE.unlink(missing_ok=True)
    pyautogui.PAUSE = 0
    pyautogui.FAILSAFE = True

    start_display = dt.datetime.fromtimestamp(
        start_epoch, tz=dt.timezone.utc
    ).isoformat().replace("+00:00", "Z")
    print(f"Shared start: {start_display}")
    print(f"First click in approximately {seconds_until_start:.2f} seconds.")
    print(f"Click interval: {args.interval} seconds.")
    print(f"Click backend: {args.backend}.")
    if args.x is None:
        print("Clicking at the current mouse position.")
    else:
        print(f"Clicking at screen position ({args.x}, {args.y}).")
    print("Run stop_clicker.bat, press Ctrl+C, or move the mouse top-left to stop.")

    click_number = 0
    try:
        while args.count == 0 or click_number < args.count:
            if STOP_FILE.exists():
                print("\nStopped by stop_clicker.bat.")
                STOP_FILE.unlink(missing_ok=True)
                break
            target_counter = start_counter + click_number * args.interval
            precise_wait(target_counter)
            if STOP_FILE.exists():
                print("\nStopped by stop_clicker.bat.")
                STOP_FILE.unlink(missing_ok=True)
                break
            perform_click(args.backend, args.x, args.y, args.button)
            click_number += 1
            actual_time = dt.datetime.now(dt.timezone.utc).isoformat(
                timespec="milliseconds"
            ).replace("+00:00", "Z")
            print(f"Click {click_number}: {actual_time}")
    except KeyboardInterrupt:
        print("\nStopped.")
    except pyautogui.FailSafeException:
        print("\nStopped using the PyAutoGUI failsafe.")


if __name__ == "__main__":
    try:
        main()
    except Exception as error:
        print(f"Unexpected error: {error}", file=sys.stderr)
        sys.exit(1)
