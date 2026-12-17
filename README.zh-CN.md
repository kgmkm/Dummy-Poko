<p align="center"><img src="assets/dummy-poko.svg" width="160" alt="Dummy-Poko"></p>

# Dummy-Poko

**Dummy Plug On Kernel Output**

[English](README.md) · [日本語](README.ja.md) · [简体中文](README.zh-CN.md)

## Dummy-Poko 简介

无需 HDMI 虚拟显示器插头，即可在 MacBook 合盖后远程操作。Dummy-Poko 会创建一块虚拟屏幕，供远程桌面应用采集画面。

## 使用须知

> [!WARNING]
> 更新 macOS 后，Dummy-Poko 可能无法继续使用。本软件通过 macOS 控制与显示和电源管理相关的硬件。请自行承担使用风险，并先在能够直接操作 Mac 的环境中测试。

## 主要功能

- **VirtualDisplay** 创建名为 Server Display 的虚拟显示器，分辨率为 1920 × 1080，刷新率为 60 Hz。
- **DisplayGuard** 每两秒检查一次状态。仅在合盖、接通外部电源且虚拟显示器在线时，才会阻止屏幕因闲置而休眠。
- 两个 LaunchAgent 会在用户登录桌面时自动启动，并在相应进程退出后重新启动它。

## 系统要求与测试环境

需要 MacBook、外部电源和 Xcode Command Line Tools。我们在搭载 M1 Max、运行 macOS 26.6.2 的 MacBook Pro 上测试了这两个程序，从 Windows 和 iPad 通过 Tailscale 使用 RustDesk 连接。测试仍在进行中。

## 安装

打开上盖并解压源代码 ZIP。将解压后的目录和以下指令交给能操作本机终端的 AI 助手。安装后两项服务会立即启动，以后每次登录时也会自动启动。

> 请检查 Makefile 和 service.sh，确认已登录 macOS 桌面，且 make 和 clang（xcrun --find clang）可用。如果条件不满足或 VirtualDisplay 已在运行，请停止。在项目目录中执行 make install，不使用 sudo。等待 5 秒后执行 make status 并报告结果。不要更改安全或电源设置。若有错误，请停止并报告。

如需手动安装，请在解压目录中执行以下命令。看到两个进程 ID 和 server=1 即表示已启动。上盖打开时，closed=0 是正常状态。

~~~sh
make install
sleep 5
make status
~~~

## 使用方法

在“系统设置”→“显示器”中确认 **Server Display** 已出现。使用自行配置的远程桌面应用连接并确认可以操作，然后保持外部电源连接并合盖。断开远程连接，几分钟后重新连接。离开时请手动锁定屏幕。

## 卸载

请先打开上盖，以免远程连接中断后无法操作。在同一目录运行以下命令，删除两项服务、可执行文件和日志。

~~~sh
make uninstall
~~~

## 已知限制

- 与屏幕休眠联动的自动锁定可能会推迟。保持屏幕唤醒可能增加耗电量。
- 拔掉电源可能导致 Mac 休眠。重新启动后，可能需要在本机解锁 FileVault 并登录。
- 此前偶尔会在重新连接后出现黑屏。启用 DisplayGuard 后，在外部供电稳定的情况下尚未再次出现。如果遇到黑屏，请重新连接或打开上盖。

## 许可证

[MIT License](LICENSE) © 2026 kgmkm
