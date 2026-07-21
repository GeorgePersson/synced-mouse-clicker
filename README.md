# Synced Mouse Clicker

A small Windows tool that lets two computers start clicking at the same shared
UTC time. It clicks every 6 seconds by default.

## Install (both people)

1. Download this repository using **Code > Download ZIP**, then extract it.
2. Install [Python for Windows](https://www.python.org/downloads/windows/).
   During installation, select **Add python.exe to PATH**.
3. Double-click `install.bat`.
4. In Windows, open **Settings > Time & language > Date & time**, enable
   automatic time, and click **Sync now**.

## Start

1. One person double-clicks `generate_start.bat`.
2. Send the displayed timestamp to the other person.
3. Both people double-click `start_clicker.bat` and paste the same timestamp.
4. Put the mouse over the place you want clicked before the countdown ends.

The clicker starts about one minute after the timestamp is generated and clicks
every 6 seconds.

## Stop

Double-click `stop_clicker.bat`. The clicker stops before the next click.

You can also stop it by pressing **Ctrl+C** in its window or moving the mouse
quickly to the top-left corner of the screen.

## Timing note

The clicks should be close when both Windows clocks are synchronized, but exact
mathematical simultaneity cannot be guaranteed because each computer processes
mouse input independently.
