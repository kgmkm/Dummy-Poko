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

在菜单栏 **Poko** 中切换模式。首次启动默认为 **Off**。**Virtual Display** 添加 1080p、60 Hz 的虚拟屏幕。**Server** 还会阻止屏幕因闲置而休眠。**Eco Server** 使用 30 Hz，节电效果尚未测量。

仅当屏幕正常、合盖、连接外部电源且电量至少为 20% 时才会阻止屏幕休眠。除监听通知外，每 20 秒复查一次。如果应用卡住，保护会在最后一次续期 60 秒后失效。

## 系统要求与测试环境

需要 macOS 13 或更高版本及 Xcode Command Line Tools。开发环境为 M1 Max MacBook Pro（macOS 26.6.2）。Windows 和 iPad 通过 Tailscale 使用 RustDesk 的测试基于旧版。其他系统版本尚未验证。

## 安装

打开上盖并解压 ZIP。将目录和以下指令交给本机 AI 助手。

> 请检查 Makefile 和 service.sh，确认已登录 macOS 桌面，且 make 和 clang 可用。如果旧版已安装或正在运行，请停止。以普通用户身份依次执行 make test、make install 和 make status，保留 Off 模式并报告结果。不要修改安全或电源设置，出错时停止。

安装位置为 ~/Applications。手动安装请运行以下命令。

~~~sh
make test
make install
make status
make report
~~~

安装后，请 AI 助手运行 `make report` 并显示结果。首次启动时请保持开盖并将内置屏幕设为主屏。应用会临时添加屏幕，检查 60 Hz、30 Hz 和防休眠功能，约 30 秒内结束。窗口位置可能改变。屏幕布局必须恢复才能通过。若跳过或失败，请保留 Off 并通过 **Run 30-second check** 重试。系统死机时无法保证恢复。

**可选合盖测试**　连接外部电源且电量至少为 20%，在 Off 下选择 **Test with lid closed**。听到 Ping 后 15 秒内合盖，听到 Glass 后打开。即使无声也请在合盖 30 秒后打开。未听到开始音时不要合盖。测试检查 60 Hz 下连续 17 秒的状态，远程画面需另行确认。

**可选反馈**　AI 应先展示结果并询问用户。运行 `make share` 后，由本人核对预览并输入 SHARE，才会通过 gh 以当前 GitHub 账号在 Hardware compatibility reports 中发布机型标识、系统和应用版本及结果。如果没有对应的 Issue，会先询问是否新建。信息将来可能公开。没有权限时仅在本机查看。

## 使用方法

菜单栏显示当前后端和刷新率。闪电表示正在阻止屏幕休眠。点击可切换模式、运行诊断或修改设置。菜单栏空间不足时可选择 Settings → Show icon only。也可从 Finder 重新打开应用并选择 All controls。

打开上盖，选择 Off，等待内置屏幕恢复后再选 **Auto / Backend A / Backend B**。Auto 优先使用 A，仅在创建前的兼容性检查确认 A 不可用时选择 B。B 为实验功能，仅适用于 arm64 系统版本 25G83。两个后端分别保存测试结果。通过测试后再选择模式。日常远程操作推荐 Eco Server（30 Hz）。

选择模式，等待显示 Ready，确认远程操作正常后再合盖。闪电表示正在防止屏幕休眠。使用 Copy Diagnostics 或 make status 查看状态。可选择 Start at Login。重新启动应用时会恢复上次的模式。Off 移除虚拟屏幕，Quit 退出应用。离开时请手动锁屏。

## 卸载

打开上盖，选择 Off，然后选择 Quit Dummy-Poko。在源码目录中执行以下命令，删除应用、登录项和保存的模式。

~~~sh
make uninstall
~~~

## 已知限制

- 自动锁屏可能会延迟。拔掉电源后电脑可能会休眠。电池供电时虚拟屏幕仍然存在，直到手动停止。
- 无法阻止强制休眠或解锁 FileVault。系统更新后请在本机测试。应用崩溃后需手动启动。若未能持续正常运行，最多重试三次。重新选择模式即可重试。
- 旧版曾在重新连接时出现黑屏。请尝试重新连接或打开上盖。无人值守前请验证恢复能力与发热情况。

## 许可证

[MIT License](LICENSE) © 2026 kgmkm
