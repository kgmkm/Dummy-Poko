<p align="center"><img src="assets/dummy-poko.svg" width="160" alt="Dummy-Poko"></p>

# Dummy-Poko

**Dummy Plug On Kernel Output**

[English](README.md) · [日本語](README.ja.md) · [简体中文](README.zh-CN.md)

## About Dummy-Poko

Dummy-Poko lets you control a MacBook remotely with the lid closed, without an HDMI dummy plug. It creates a virtual display that remote desktop apps can capture. It’s designed for running a MacBook as a server and can also keep the Mac awake with the lid open.

## Before you start

> [!WARNING]
> **Dummy-Poko is experimental.** Use it in a well-ventilated area and stop if you notice anything unusual.
>
> **On the first day after installation, avoid leaving the Mac unattended unless you can quickly reach it and open the lid.**
>
> macOS updates may break compatibility. Use Dummy-Poko at your own risk.
>
> Ensure adequate ventilation for demanding workloads such as generative AI.

> [!IMPORTANT]
> Start with the 30-second check with the lid open. Before unattended use, verify that you can connect and reconnect after closing the lid while the Mac is within reach.

## Features

<p align="center"><img src="assets/menu-bar.png" width="635" alt="Dummy-Poko menu in Japanese showing Backend B at 30 Hz with the lid open"></p>

**Enable virtual display** adds a 1080p screen. **Server (prevent display sleep)** controls idle display sleep prevention independently. Choose **Refresh rate → 30 Hz** (default) or **60 Hz** with either setting. The display starts disabled on a new installation. Disabling it releases the display guard but remembers the server and refresh preferences.

**Keep Mac awake with lid open (AC)** lets long jobs such as AI inference continue while the screen sleeps. Off by default, it prevents idle system sleep with the lid open, AC connected and at least 20% battery, even with the virtual display off. macOS still controls display sleep and locking. Closing the lid releases this assertion and the closed-lid Server policy takes over. The setting persists across launches. Any cooling benefit is unverified.

**Display sleep settings…** opens System Settings → Lock Screen. Choose separate display timeouts for battery and AC power. Opening the settings leaves the display and current values unchanged.

With the lid closed, Server prevents display sleep while the virtual screen is active. If that screen is identified and asleep, only idle system sleep is inhibited. A missing or mismatched display gets no protection. Reconnection is not guaranteed.

Both lid modes require AC and at least 20% battery. After a reading below 20%, protection resumes at 22%. Notifications and 20-second checks renew a lease that expires 60 seconds after the last renewal if the app stalls.

When AC returns within 30 seconds of a detected power loss in closed-lid Server mode, the app monitors recovery and may request display wake once by reporting local activity. This can delay automatic locking. A working 30 or 60 Hz display keeps its guard even if macOS restores the other refresh rate. Closed-lid sleep can still interrupt access. Open the lid before changing cables when remote availability matters.

## Requirements and testing

For **MacBook Air and MacBook Pro with Apple silicon**. **Intel-based MacBooks are unsupported.** Requires macOS 13 or later and Xcode Command Line Tools. The table shows initial check results.

On the M1 Max below, Backend B passed the open- and closed-lid checks in 0.4.0 (build 3). With the lid closed, we reconnected after a brief AC interruption and again after about 15½ hours disconnected on AC. Backend A has not been tested on this build.

| Model | macOS | Backend A | Backend B |
|---|---|---|---|
| MacBook Pro M1 Max (`MacBookPro18,4`) | 26.6.2 (25G83) | Pass (0.3.0) | Pass (0.4.0) |
| Other Apple silicon MacBooks | — | Untested | Untested |

## Installation

Open the lid and use the built-in display as the main screen. Copy this request into an AI agent that can run commands on this Mac.

> Install Dummy-Poko on this Mac from https://github.com/kgmkm/Dummy-Poko. Stop on Intel Macs or if Dummy-Poko is installed or running. Check for a logged-in macOS desktop session, Git, make and clang. Clone the repository into a new directory. Use the requested tag or commit. Otherwise record and show the initial HEAD commit ID. Check out that exact commit before proceeding. Review the README, Makefile and service.sh. Stop if this version lacks the initial 30-second check or `make report`. As the current user, run `make test`, `make install`, `make status` and `make report` in order. Leave the virtual display disabled and show me the initial check results. Keep security and power settings unchanged. Stop and report any errors.

The app installs in `~/Applications`. To install manually, run these commands in Terminal.

~~~sh
git clone https://github.com/kgmkm/Dummy-Poko.git
cd Dummy-Poko
git rev-parse HEAD
git switch --detach HEAD
make test
make install
make status
make report
~~~

On first launch the app briefly adds a display, checks 60 and 30 Hz and the power assertion, then exits the test in about 30 seconds or less. Keep the lid open and use the internal main display. Windows may move. PASS requires matching screen layouts. On SKIP or failure, keep the display disabled and use **Run 30-second check** to retry. A timeout cannot recover a frozen OS.

**Optional physical test.** With the display disabled, choose **Test with lid closed** on AC with at least 20% battery. Close within 15 seconds of Ping. Open at Glass or after 30 seconds even if silent. If no Ping, leave open. A pass checks 17 seconds at 60 Hz, not remote access.

**Test remote access after closing the lid**

Before unattended use, keep the Mac within reach. After the initial check passes, enable the virtual display, keep AC connected and physically close the lid. Start a new connection from another device and verify that you can control the Mac. Disconnect, wait a few minutes and reconnect with the lid still closed. Open the lid if the connection fails.

## Share your results

If you have a GitHub account, please leave a comment in [Hardware compatibility reports](https://github.com/kgmkm/Dummy-Poko/issues/1). Successes, failures and skipped checks all help. Review the output of `make report` and add whether you could connect and reconnect with the lid closed. Omit serial numbers, IP addresses, credentials and other personal information.

**Optional sharing.** AI agents should show you the results and ask for permission before posting. You can post a comment in your browser or run `make share`. The command previews the report and uses `gh` to post your model identifier, macOS and app versions, and test results only after you type `SHARE`. If the reporting issue is missing, the command asks before creating one. Your GitHub username appears alongside the public report. If you lack permission to post, keep the report local.

## Usage

The menu bar shows the active backend and refresh rate. A lightning bolt means idle display sleep prevention is active. Click to change display settings, run diagnostics or change settings. Choose Settings → Show icon only for a crowded menu bar. Reopen Dummy-Poko in Finder for the same controls.

With the lid open, disable the virtual display and wait for the internal screen before switching backends. Auto prefers A. It only tries B if A fails preflight. B is experimental and limited to arm64 build 25G83. Checks are saved separately for each backend.

Enable the display and select Server if needed. The bolt indicates active sleep prevention. Lock manually before leaving. Uninstalling clears preferences. Checks are specific to macOS, app version, build and backend. Retest locally and re-enable the screen after updating.

## Uninstallation

Open the lid, disable the display, then Quit Dummy-Poko. Run the following in the source directory to remove the app, login registration and saved settings.

~~~sh
make uninstall
~~~

## Known limitations

- Forced sleep and FileVault prompts can interrupt access. Relaunch manually after a crash.
- The app does not recreate a display with the lid closed. Repairs stop after three retries. Creation failures get one extra attempt after about two minutes with the lid open. Open the lid and choose Retry recovery if needed.
- Black screens occurred during earlier remote tests. Try reconnecting or open the lid. Avoid unattended operation until you have checked recovery and thermal behavior on your Mac.
- Keeping the display awake for extended periods may increase heat, power consumption and battery wear.
- Dummy-Poko uses macOS to create a virtual display and prevent idle sleep. It leaves fan and charging settings unchanged.
- We haven’t measured how much cooling an open lid or laptop cooler provides, or how power consumption differs between 30 and 60 Hz. You can shorten the display timeout in Lock Screen settings, for example to one minute.
- With the lid closed, preventing display sleep may stop automatic locking from working. Lock the Mac manually before stepping away. While the Mac is within reach, verify that you can reconnect after locking it.
- The virtual display remains enabled on battery power. Open the lid and disable the virtual display before carrying the Mac.

## License

[MIT License](LICENSE) © 2026 kgmkm
