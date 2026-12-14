<p align="center">
  <img src="artwork/mark.png" width="88" alt="ChargeWatt 标志">
</p>
<h1 align="center">ChargeWatt</h1>
<p align="center">
  <b>看一眼菜单栏，就知道有多少瓦正在充进电池。</b><br>
  仅充电时显示 · 原生 Swift · 无第三方依赖
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-13%2B-202938?logo=apple&amp;logoColor=white" alt="macOS 13+">
  <img src="https://img.shields.io/badge/Swift-AppKit-F05138?logo=swift&amp;logoColor=white" alt="Swift 和 AppKit">
  <img src="https://img.shields.io/badge/dependencies-0-007D83" alt="零第三方依赖">
  <a href="https://github.com/ybyllc/ChargeWatt/stargazers"><img src="https://img.shields.io/github/stars/ybyllc/ChargeWatt?style=flat&amp;color=0879B1" alt="GitHub Stars"></a>
</p>

<p align="center">
  <a href="#快速安装">快速安装</a> · <a href="#使用">使用</a> · <a href="#和-stats-对比">性能对比</a> · <a href="#常见问题">常见问题</a>
</p>

<p align="center">
  <img src="artwork/menu-bar.png" width="800" alt="ChargeWatt 菜单栏显示示意图，白色的 31W 紧邻系统电池图标左侧">
  <br><sub>菜单栏显示示意图 · 图中电池充电功率约为 31 W</sub>
</p>

## 功能

- **只在充电时出现。** 拔掉电源、充满或暂停充电时，瓦数和它占用的菜单栏空间一起消失。
- **一眼看瓦数，点开看详情。** 菜单显示电量、预计充满时间和整机输入功率，具体取决于设备提供的数据。
- **停充后停止轮询。** 充电时约每 4 秒刷新一次，停充后等待系统通知。没有 Dock 图标。

## 快速安装

需要 macOS 13 或更高版本，以及 Apple 命令行开发工具。若尚未安装，先运行 `xcode-select --install`。目前只提供源码，暂无预编译 Release。

在已登录桌面的 Mac 上打开终端，运行以下命令。

```sh
git clone https://github.com/ybyllc/ChargeWatt.git
cd ChargeWatt
make check
make install
```

应用会安装到 `~/Applications/ChargeWatt.app` 并启动。**如果电池没有在充电，菜单栏暂时不会有变化。** 更新时在项目目录运行 `git pull --ff-only && make install`。

## 使用

点击瓦数查看打开菜单时的读数。勾选「登录时启动」后，下次登录由用户级 LaunchAgent 启动应用。取消勾选会删除登录项，当前进程继续运行。选择「退出 ChargeWatt」可结束本次运行。

<details>
<summary><b>未充电时，如何控制自启或预览菜单？</b></summary>

在终端设置应用路径，再按需选择一条命令。

```sh
BIN="$HOME/Applications/ChargeWatt.app/Contents/MacOS/ChargeWatt"
```

| 命令 | 用途 |
| --- | --- |
| `"$BIN" --login-on` | 启用登录启动 |
| `"$BIN" --login-off` | 关闭登录启动 |
| `"$BIN" --preview 42` | 模拟显示 42W |
| `"$BIN" --preview 0` | 模拟停充隐藏 |
| `"$BIN" --preview live --rebuild --show-menu` | 使用真实读数，移除并重建状态项，充电时展开菜单 |

预览是单独的进程。如果正式应用已显示，先退出它可避免重复图标。预览禁用登录项开关，约 100 秒后退出，也可按 Ctrl-C 提前结束。用 `open -g ~/Applications/ChargeWatt.app` 恢复正式运行。

</details>

## 和 Stats 对比

| 你想看什么 | 适合的工具 |
| --- | --- |
| 只想在充电时看到电池接收的瓦数 | ChargeWatt |
| 还要同时监控 CPU、内存、网络等系统指标 | [Stats](https://github.com/exelban/stats) |

### 本机实测

**当前版本单独复测** · 真实充电 60 秒，累计 CPU 时间增加 0.04 秒，平均约占单核 **0.067%**，物理内存约 **13.2 MiB**，空闲唤醒增加 5 次。

下表来自较早一次 **60 秒同步采样**。当时运行的是 ChargeWatt 早期原生标题版，Stats 合计包含主进程和 WidgetsExtension。

| 状态 | 平均 CPU | 物理内存 | 空闲唤醒 |
| --- | ---: | ---: | ---: |
| ChargeWatt · 模拟停充 | ≈0% | 8.0 MiB | 0 |
| ChargeWatt · 实际充电 | 0.07% | 14.2 MiB | 2 |
| Stats · 合计 | 6.47% | 49.9 MiB | 47 |

两次测试均在 macOS 27.3、Apple Silicon（arm64）上进行。Stats 开启了更多监控模块，结果仅代表当时的配置和负载。未测 Intel、发热或实际耗电量。

<details>
<summary><b>采样方法与进程明细</b></summary>

同步测试每 5 秒记录一次，共 13 个采样点。平均 CPU 为累计 CPU 时间差除以实际经过时间，100% 对应一个核心。物理内存取 `proc_pid_rusage` 的平均物理占用，空闲唤醒取 `ri_pkg_idle_wkups` 的增量。

| 进程 | CPU 时间 | RSS | 物理内存 |
| --- | ---: | ---: | ---: |
| ChargeWatt 模拟停充 | 0.00 s | 24.6 MiB | 8.0 MiB |
| ChargeWatt 实际充电 | 0.04 s | 34.3 MiB | 14.2 MiB |
| Stats 主进程 | 3.46 s | 43.8 MiB | 38.5 MiB |
| WidgetsExtension | 0.42 s | 14.4 MiB | 11.3 MiB |

`ps` 累计时间精度为 0.01 秒。0.00 秒仍可能包含少量工作。模拟停充实例保持系统通知和预览退出任务，测试时没有实际拔线。RSS 相加可能重复计算共享页。

</details>

## 工作原理

1. **判断充电状态。** 启动、唤醒或收到电源通知时，通过 IOKit 读取 `AppleSmartBattery`。仅在确认充电时创建状态项和刷新定时器。
2. **计算电池功率。** 电压（mV）× 瞬时电流（mA）÷ 1,000,000 得到瓦数。若数值缺失、非正或越界，依次尝试 `PowerTelemetryData.BatteryPower` 和 `BatteryData.BatteryPower`。均无效时显示横线。
3. **按需更新界面。** 用 AppKit 原生按钮显示等宽数字。只有文字变化时才更新标题，不启动外部命令。停止充电后移除按钮和定时器。

## 常见问题

<details>
<summary><b>接上电源了，为什么看不到瓦数？</b></summary>

接通电源时，Mac 仍可能因电池已满或系统暂停充电而停止向电池供电。运行 `pmset -g batt` 查看状态。如果没有内置电池或系统未提供充电状态，图标也会隐藏。

</details>

<details>
<summary><b>为什么瓦数低于充电器标注的功率？</b></summary>

充电器标注的是额定输出能力。整机输入还要供给屏幕、芯片等部件。一次实测中，整机输入为 55.1 W，电池端约为 39.0 W（11,615 mV × 3,359 mA）。菜单栏显示后者。不同传感器的采样时间可能略有差异。

</details>

<details>
<summary><b>ChargeWatt 自己耗电多少？</b></summary>

目前只有 CPU、内存和唤醒数据，无法据此准确换算耗电量。停充后进程仍会接收电源和唤醒通知，因此偶尔会有活动。

</details>

<details>
<summary><b>支持 Intel Mac 吗？</b></summary>

构建时使用本机架构。当前只实测过 Apple Silicon，Intel Mac 的电池字段和读数尚未验证。

</details>

<details>
<summary><b>怎样把瓦数移到电池旁边？</b></summary>

按住 ⌘ 拖动瓦数即可。应用首次显示时尝试使用非官方位置偏好键，把瓦数放到电池左侧，已有位置不会被覆盖。系统可能忽略该设置并采用默认位置，菜单栏管理工具也可能影响排列。

</details>

<details>
<summary><b>如何卸载？</b></summary>

在克隆的项目目录中执行以下命令，停止应用并移除安装副本和登录项。源码目录会保留。

```sh
make uninstall
```

</details>

## 开发与验证

核心代码在 [ChargeWatt.swift](ChargeWatt.swift)。`make build` 构建本地签名的优化版本，`make check` 验证读数回退、菜单状态、隐藏与重建，并打印当前电池读数。

复测时关闭菜单，等待进程稳定，间隔 60 秒运行两次以下命令，对照累计 CPU 时间 `TIME`。

```sh
ps -o pid,%cpu,rss,time -p "$(pgrep -x ChargeWatt)"
```

在 macOS 27.3 上，给状态栏按钮添加文本子视图曾触发持续快照重绘。当前使用原生 `attributedTitle`。修改显示逻辑后，可用活动监视器的「取样进程」检查是否再次出现持续重绘。
