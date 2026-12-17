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

Choose a mode in the **Poko** menu. First launch starts **Off**. **Virtual Display** adds a 1080p screen at 60 Hz. **Server** adds idle display sleep prevention. **Eco Server** requests 30 Hz. Power savings have not been measured.

The guard requires a healthy display, a closed lid, AC and at least 20% battery. A 60-second lease expires if the app stalls. The app checks notifications and rechecks every 20 seconds.

## Requirements and testing

Requires macOS 13 or later and Xcode Command Line Tools. Development machine: M1 Max MacBook Pro, macOS 26.6.2. Only the earlier version was tested with Windows and iPad over RustDesk and Tailscale. Other macOS versions are unverified.

## Installation

Open the lid and extract the ZIP. Give a local agent the project folder and this prompt.

> Inspect Makefile and service.sh. Check macOS, a graphical session, make and clang. Stop if an older version is running or installed. Run make test and make install as the current user, then make status. Leave Off selected. Report errors and stop without changing security or power settings.

The app installs in ~/Applications. For manual installation run the commands below.

~~~sh
make test
make install
make status
~~~

## Usage

Check remote access before closing the lid. Choose a mode and wait for Ready. The bolt indicates an active guard. Use Copy Diagnostics or make status to check the latest result. Start at Login is optional. The app remembers your mode across launches. Off removes the screen. Quit exits the app. Lock manually before leaving.

## Uninstallation

Open the lid, choose Off, then Quit Dummy-Poko. Run the following in the source directory to remove the app, login registration and saved mode.

~~~sh
make uninstall
~~~

## Known limitations

- Automatic lock may be delayed. Unplugging AC may put the Mac to sleep. A virtual screen remains on battery until stopped.
- No protection against forced sleep or FileVault prompts. After updates test locally. A process crash requires manual relaunch. Recovery stops after three retries without sustained health. Select the mode again to retry.
- Black screens occurred during earlier remote tests. Try reconnecting or open the lid. Avoid unattended operation until you have checked recovery and thermal behavior on your Mac.

## License

[MIT License](LICENSE) © 2026 kgmkm
