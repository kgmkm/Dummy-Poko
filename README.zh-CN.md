<p align="center"><img src="assets/dummy-poko.svg" width="160" alt="Dummy-Poko"></p>

# Dummy-Poko

**Dummy Plug On Kernel Output**

[English](README.md) · [日本語](README.ja.md) · [简体中文](README.zh-CN.md)

## Dummy-Poko 简介

无需 HDMI 虚拟显示器插头，即可在 MacBook 合盖后远程操作。Dummy-Poko 会创建一块虚拟屏幕，供远程桌面应用采集画面。

## 使用须知

> [!WARNING]
> **Dummy-Poko 是实验性软件。** 长时间阻止屏幕休眠可能增加发热量、耗电量和电池负担。请在通风良好的地方使用，如有异常请停止使用。
>
> Dummy-Poko 使用 macOS 创建虚拟屏幕并阻止闲置休眠，不更改风扇或充电设置。更新 macOS 后可能无法使用，请自行承担使用风险。
>
> 运行生成式 AI 等高负载任务时请保持通风。开盖或使用散热器的降温效果以及 30 Hz 与 60 Hz 的功耗差异尚未测量。可在“锁定屏幕”中缩短熄屏时间（例如 1 分钟）。
>
> **不建议在无法及时开盖的地方无人值守运行。** 阻止屏幕休眠可能导致自动锁屏无法触发。离开前请手动锁屏，并事先测试锁屏后能否重新连接。使用电池时虚拟屏幕仍会保留。携带前请开盖并关闭虚拟屏幕。

> [!IMPORTANT]
> 请先在开盖状态下通过 30 秒检查。无人值守前，请在能直接操作 Mac 的地方合上电脑盖，确认可以远程连接和重新连接。

## 主要功能

<p align="center"><img src="assets/menu-bar.png" width="635" alt="Dummy-Poko 日文菜单，开盖时使用后端 B，刷新率为 30 Hz"></p>

**Enable virtual display** 添加 1080p 虚拟屏幕。**Server (prevent display sleep)** 可单独控制防休眠功能。无论是否启用 Server，都可以在 **Refresh rate** 中选择 30 Hz（默认）或 60 Hz。首次安装时这些选项均关闭。关闭虚拟屏幕后会解除屏幕防休眠，保留 Server 和刷新率偏好。

**Keep Mac awake with lid open (AC)** 适用于屏幕熄灭后仍需继续运行的任务，例如 AI 模型推理。此选项默认关闭。开盖、连接外部电源且电量至少为 20% 时，即使关闭了虚拟屏幕，也会阻止系统闲置休眠。屏幕休眠和锁屏仍由 macOS 控制。合盖后此功能暂停，改用合盖时的 Server 设置。应用会记住此选项。降温效果尚未验证。

**Display sleep settings…** 打开“系统设置”→“锁定屏幕”，可分别设置使用电池和接入电源时的屏幕关闭时间。点击菜单不会立即关闭屏幕或自动更改设置。

合盖时，Server 会阻止活动的虚拟屏幕休眠。如果确认该屏幕的标识匹配且已熄屏，则只阻止系统闲置休眠。屏幕丢失或标识不符时停止保护。不保证能重新连接。

两种模式均需连接电源且电量至少为 20%。检测到电量低于 20% 后，达到 22% 才恢复。应用通过通知和每 20 秒一次的检查续期，若失去响应，保护会在最后一次续期 60 秒后失效。

在合盖且启用服务器功能时，如果检测到断电后 30 秒内恢复供电，应用会监测恢复状态，并可能通过报告本地用户活动请求唤醒屏幕一次。这可能会延迟自动锁定。即使恢复时刷新率在 30 Hz 和 60 Hz 之间切换，只要屏幕正常，仍会阻止屏幕闲置休眠。合盖休眠仍可能中断连接。需要保持远程连接时，请先开盖再更换电源线。

## 系统要求与测试环境

适用于**搭载 Apple 芯片的 MacBook Air 和 MacBook Pro**。**不支持搭载 Intel 处理器的 MacBook。** 需要 macOS 13 或更高版本及 Xcode Command Line Tools。下表列出首次检查的实测结果。

在下表的 M1 Max 机型上，0.4.0（Build 3）的后端 B 通过了开盖和合盖测试。在合盖状态下，断电数秒后恢复供电，以及接通电源并断开远程连接约 15 个半小时后，均能重新连接。此版本尚未测试后端 A。

| 机型 | macOS | 后端 A | 后端 B |
|---|---|---|---|
| MacBook Pro M1 Max (`MacBookPro18,4`) | 26.6.2 (25G83) | 通过 (0.3.0) | 通过 (0.4.0) |
| 其他搭载 Apple 芯片的 MacBook | — | 未测试 | 未测试 |

## 安装

打开 MacBook 上盖，将内置屏幕设为主屏。把下面的请求直接发送给能在这台 Mac 上执行命令的 AI 助手。

> 请从 https://github.com/kgmkm/Dummy-Poko 获取 Dummy-Poko 并安装到这台 Mac 上。如果是 Intel Mac，或已安装或正在运行 Dummy-Poko，请停止。确认已登录 macOS 桌面，且 Git、make 和 clang 可用。将仓库克隆到新目录，检查 使用指定的标签或提交。如果没有指定，请记录并显示克隆时 HEAD 的提交 ID。切换到该提交后再README、Makefile 和 service.sh。如果该版本不支持首次启动时的 30 秒检查或 `make report`，请停止。以普通用户身份依次运行 `make test`、`make install`、`make status` 和 `make report`。保持虚拟屏幕关闭，并向我展示首次检查结果。不要修改安全或电源设置，出错时请停止并报告。

应用安装在 `~/Applications`。如需手动安装，请在终端中执行以下命令。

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

首次启动时请保持开盖并将内置屏幕设为主屏。应用会临时添加屏幕，检查 60 Hz、30 Hz 和防休眠功能，约 30 秒内结束。窗口位置可能改变。屏幕布局必须恢复才能通过。若跳过或失败，请保留 Off 并通过 **Run 30-second check** 重试。系统死机时无法保证恢复。

**可选合盖测试**　连接外部电源且电量至少为 20%，在虚拟屏幕关闭时选择 **Test with lid closed**。听到 Ping 后 15 秒内合盖，听到 Glass 后打开。即使无声也请在合盖 30 秒后打开。未听到开始音时不要合盖。测试检查 60 Hz 下连续 17 秒的状态。

**合盖后的远程连接测试**

在无人值守前，请在能直接操作 Mac 的地方进行测试。首次检查通过后，启用虚拟显示器，保持连接外部电源并合上电脑盖。再从另一台设备发起连接，确认可以操作 Mac。断开连接，等待几分钟，保持合盖并重新连接。如无法连接，请打开电脑盖。

## 分享测试结果

欢迎在[兼容性反馈帖](https://github.com/kgmkm/Dummy-Poko/issues/1)中留言，无论成功、失败还是跳过。请核对 `make report` 的内容，并补充合盖后连接和重新连接的结果。请勿提供序列号、IP 地址或凭据。

**可选反馈**　AI 应先展示结果并询问用户。运行 `make share` 后，由本人核对预览并输入 SHARE，才会通过 gh 以当前 GitHub 账号在 Hardware compatibility reports 中发布机型标识、系统和应用版本及结果。如果没有对应的 Issue，会先询问是否新建。信息将来可能公开。没有权限时仅在本机查看。

## 使用方法

菜单栏显示当前后端和刷新率。闪电表示正在阻止屏幕休眠。点击可更改显示设置、运行诊断或修改设置。菜单栏空间不足时可选择 Settings → Show icon only。也可从 Finder 重新打开应用并选择 All controls。

打开上盖，关闭虚拟屏幕，等待内置屏幕恢复后再切换后端。Auto 优先使用 A，仅在创建前的兼容性检查确认 A 不可用时选择 B。B 为实验功能，仅适用于 arm64 系统版本 25G83。两个后端分别保存测试结果。

打开虚拟屏幕，按需勾选 Server。离开时请手动锁屏。卸载会清除设置。检查结果与 macOS、应用版本、构建号和后端绑定。更新后请在本机重新检查并启用虚拟屏幕。

## 卸载

打开上盖，关闭虚拟屏幕，然后选择 Quit Dummy-Poko。在源码目录中执行以下命令，删除应用、登录项和保存的设置。

~~~sh
make uninstall
~~~

## 已知限制

- 强制休眠和 FileVault 可能中断连接。应用崩溃后请手动启动。
- 合盖时不会重新创建虚拟屏幕。修复最多重试三次，创建失败时开盖约两分钟后额外尝试一次。如有需要，请开盖并选择 Retry recovery。
- 旧版曾在重新连接时出现黑屏。请尝试重新连接或打开上盖。无人值守前请验证恢复能力与发热情况。

## 许可证

[MIT License](LICENSE) © 2026 kgmkm
