<p align="center"><img src="assets/dummy-poko.svg" width="160" alt="Dummy-Poko"></p>

# Dummy-Poko

**Dummy Plug On Kernel Output**

[English](README.md) · [日本語](README.ja.md) · [简体中文](README.zh-CN.md)

## About Dummy-Poko

Run a MacBook with the lid closed without an HDMI dummy plug. Dummy-Poko creates a virtual screen that a remote desktop app can capture.

## Before you start

> [!WARNING]
> A macOS update may stop Dummy-Poko from working. This software controls display and power-related hardware through macOS. Use it at your own risk. Test it with physical access to your Mac before relying on remote access.

## Features

- **VirtualDisplay** adds Server Display at 1920 × 1080, 60 Hz.
- **DisplayGuard** checks every two seconds and prevents idle display sleep while the lid is closed, AC power is connected and Server Display is online.
- Two user LaunchAgents start at graphical login and restart the processes if they exit.

## Requirements and testing

You need a MacBook, AC power and Xcode Command Line Tools. We tested the two programs on an M1 Max MacBook Pro running macOS 26.6.2 with RustDesk over Tailscale from Windows and iPad. Testing is ongoing.

## Installation

Open the lid and extract the source ZIP. Give a local AI agent with terminal access the folder and this request. Both login services start immediately after installation.

> Review the Makefile and service.sh. Check for macOS, a logged-in desktop session, make and clang (xcrun --find clang). Stop if prerequisites are missing or VirtualDisplay is already running. Run make install in the project folder without sudo. Wait five seconds, run make status, and report the result. Do not change security or power settings. If a step fails, report the error and stop.

For manual installation, run these commands in the extracted folder. Expect two process IDs and server=1. With the lid open, closed=0 is normal.

~~~sh
make install
sleep 5
make status
~~~

## Usage

Check for **Server Display** in System Settings → Displays. Connect with your own remote desktop app, verify that the screen responds, then close the lid on AC power. Disconnect and reconnect after several minutes. Lock the Mac manually before leaving it unattended.

## Uninstallation

Open the lid first to avoid losing remote access. Run this in the same folder to remove the two services, executables and their logs.

~~~sh
make uninstall
~~~

## Known limitations

- Automatic locking tied to display sleep may be delayed. Keeping the display awake may increase power use.
- Unplugging power may put the Mac to sleep. After restarting, you may need to unlock FileVault and sign in locally.
- A black screen sometimes appeared shortly after reconnecting. We have not reproduced it since enabling DisplayGuard under stable AC power. If it returns, reconnect or open the lid.

## License

[MIT License](LICENSE) © 2026 kgmkm
