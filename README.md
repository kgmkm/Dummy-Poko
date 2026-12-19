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
make report
~~~

After installation run `make report` locally. On first launch the app briefly adds a display, checks 60 and 30 Hz and the power assertion, then exits the test in about 30 seconds or less. Keep the lid open and use the internal main display. Windows may move. PASS requires matching screen layouts. On SKIP or failure, stay Off and use **Run 30-second check** to retry. A timeout cannot recover a frozen OS.

**Optional physical test.** In Off choose **Test with lid closed** on AC with at least 20% battery. Close within 15 seconds of Ping. Open at Glass or after 30 seconds even if silent. If no Ping, leave open. A pass checks 17 seconds at 60 Hz, not remote access. Verify remote video separately.

**Optional sharing.** Agents should show the result and ask before sharing. Only the user should confirm `make share` by typing SHARE after reviewing the preview. It uses gh to post the model identifier, OS/app versions and results to the Hardware compatibility reports issue as your GitHub account. If no thread exists, you can confirm creation of a new issue. The report may become public. Without access, keep the report local.

## Usage

The menu bar shows the active backend and refresh rate. A lightning bolt means idle display sleep prevention is active. Click to switch modes, run diagnostics or change settings. Choose Settings → Show icon only for a crowded menu bar. Reopen Dummy-Poko in Finder for the same controls.

With the lid open, choose Off and wait for the internal display to return before selecting **Auto / Backend A / Backend B**. Auto prefers A and only falls back when A fails the preflight before creation. B is experimental and limited to arm64 build 25G83. Check results are separate per backend. After a change, wait for a pass before enabling a mode. Eco Server (30 Hz) is recommended for routine remote use.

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
