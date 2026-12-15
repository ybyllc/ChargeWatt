<p align="center">
  <img src="artwork/mark.png" width="88" alt="ChargeWatt 标志">
</p>
<h1 align="center">ChargeWatt</h1>
<p align="center">
  <b>看一眼菜单栏，就知道充电器正在送进来多少瓦。</b><br>
  接电即显示 · 插头图标 · 原生 Swift · 无第三方依赖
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
  <img src="artwork/menu-bar.png" width="800" alt="ChargeWatt 真实截图合成：菜单栏插头图标加 55W 紧邻系统电池图标，展开菜单显示充电器输入 55.0 W、电量 90% · 充电中、电池充入 42.0 W、约 60 分钟充满">
  <br><sub>真实截图合成：<code>--preview 55 --preview-charging</code> 预览场景（充电中）</sub>
</p>

## 功能

- **显示充电器的实际输入功率。** 只要接着外部电源就显示，不管电池是在充电、已充满还是暂停充电；拔掉电源才隐藏。它读的是系统遥测里的整机输入（`SystemPowerIn`），包含屏幕和芯片的耗电，不是电池端功率，也不是充电器的额定瓦数。
- **插头图标。** 数字前有一个插头小图标，提示这是「充电头正在输入多少」，而不是「有多少充进了电池」。菜单栏只显示整数瓦。
- **点开看详情。** 展开菜单能看到带小数的整机输入、电量与状态；正在充电时，再额外显示电池端实际充入的功率和预计充满时间。
- **低占用。** 接电时约每 4 秒刷新一次，数值没变就不重绘；拔电后移除状态项和定时器，只等待系统通知。没有 Dock 图标。

## 快速安装

需要 macOS 13 或更高版本，以及 Apple 命令行开发工具。若尚未安装，先运行 `xcode-select --install`。目前只提供源码，暂无预编译 Release。

在已登录桌面的 Mac 上打开终端，运行以下命令。

```sh
git clone https://github.com/ybyllc/ChargeWatt.git
cd ChargeWatt
make check
make install
```

应用会安装到 `~/Applications/ChargeWatt.app` 并启动。**只要接着电源，菜单栏电池图标左侧就会出现插头图标和瓦数；拔掉电源自动隐藏。** 更新时在项目目录运行 `git pull --ff-only && make install`。

## 使用

点击瓦数查看打开菜单时的读数：菜单栏取整显示，菜单里保留一位小数和更多细节。勾选「登录时启动」后，下次登录由用户级 LaunchAgent 启动应用。取消勾选会删除登录项，当前进程继续运行。选择「退出 ChargeWatt」可结束本次运行。

<details>
<summary><b>如何控制自启或预览菜单？</b></summary>

在终端设置应用路径，再按需选择一条命令。

```sh
BIN="$HOME/Applications/ChargeWatt.app/Contents/MacOS/ChargeWatt"
```

| 命令 | 用途 |
| --- | --- |
| `"$BIN" --login-on` | 启用登录启动 |
| `"$BIN" --login-off` | 关闭登录启动 |
| `"$BIN" --preview 42` | 模拟「接电未充电、充电器输入 42W」 |
| `"$BIN" --preview 55 --preview-charging` | 模拟「充电中、输入 55W、电池充入 42W、约 60 分钟充满」 |
| `"$BIN" --preview 0` | 模拟拔掉电源后隐藏 |
| `"$BIN" --preview live --rebuild --show-menu` | 使用真实读数，移除并重建状态项，并展开菜单 |

预览是单独的进程，不会改动真实电源状态。如果正式应用已显示，先退出它可避免重复图标。预览禁用登录项开关，约 100 秒后退出，也可按 Ctrl-C 提前结束。用 `open -g ~/Applications/ChargeWatt.app` 恢复正式运行。

</details>

## 和 Stats 对比

| 你想看什么 | 适合的工具 |
| --- | --- |
| 只想在菜单栏看充电器实际输入了多少瓦 | ChargeWatt |
| 还要同时监控 CPU、内存、网络等系统指标 | [Stats](https://github.com/exelban/stats) |

### 本机实测

**当前版本（1.1，带插头图标）单独复测** · macOS 27.3、Apple Silicon，真实状态为「90% · AC 接入未充电」，连续 60 秒：累计 CPU 时间增加 **0.04 秒**，平均约占单核 **0.066%**，常驻内存（`ps` RSS）约 **9–15 MiB**（系统压缩内存波动）。之前 1.0 在真实充电状态下的 60 秒测试为 0.067%、物理内存 13.2 MiB，两种状态占用相当。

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

1. **判断是否接着电源。** 启动、唤醒或收到电源通知时，通过 IOKit 读取 `AppleSmartBattery`。只要 `ExternalConnected` 为真就创建状态项和刷新定时器，不再要求 `IsCharging`；拔电后移除状态项和定时器。
2. **读取充电器输入功率。** 优先取 `PowerTelemetryData.SystemPowerIn`（毫瓦，除以 1000 得瓦）。缺失或异常时，用 `SystemLoad` 加上充电中的电池功率作为回退；绝不拿适配器额定 `Watts` 冒充实际输入。都没有时显示「— W」。
3. **读取电池端功率（仅详情里展示）。** 只有确认正在充电时才计算：电压（mV）× 瞬时电流（mA）÷ 1,000,000 得到瓦数；若数值缺失、非正或越界，依次尝试 `PowerTelemetryData.BatteryPower` 和 `BatteryData.BatteryPower`。
4. **按需更新界面。** 用 AppKit 原生按钮（模板插头图标 + 等宽数字标题）显示，不接受任何自定义子视图。只有显示内容变化时才更新标题，不启动外部命令。菜单内容复用最近一次实际显示的读数，打开菜单时不会跳数。

## 常见问题

<details>
<summary><b>插着电但电池没在充电，为什么还显示十几瓦？</b></summary>

因为菜单栏显示的是**充电器的实际输入**，不是电池收到的功率。即使电池已经到 90% 或已充满，只要接着电源，屏幕、芯片、内存等仍在耗电，这部分都由充电器供给，所以会有几瓦到十几瓦。要确认电池状态可在终端运行 `pmset -g batt`，或点开菜单看「电量 … · 未充电 / 已充满」。

</details>

<details>
<summary><b>为什么充电时菜单栏的瓦数比「电池充入」大？</b></summary>

整机输入 = 系统正在消耗的功率 + 真正充进电池的功率（再扣除一点适配器与充电电路的损耗）。例如一次实测中充电器输入为 55.0 W、电池端为 42.0 W，差值是这台 Mac 当时的运行功耗。两者都会显示：主读数在菜单栏，电池端只在点开后的详情里，且仅充电时出现。

</details>

<details>
<summary><b>为什么显示的瓦数远低于充电器上标的 60W / 65W？</b></summary>

充电器外壳标的是额定最大输出能力，实际送来多少取决于 Mac 当下的负载和电池的充电阶段。插电但不充电、或者电池快满时，读数明显偏低是正常的；只有重负载叠加低电量快充时才会接近额定值。

</details>

<details>
<summary><b>拔掉电源后为什么图标消失了？</b></summary>

用电池供电时没有「充电器输入」可言，应用会移除状态项并停掉定时器，等系统电源通知再恢复，这样不占菜单栏空间也不耗电。

</details>

<details>
<summary><b>为什么读数偶尔变成「<0.1W」或「— W」？</b></summary>

系统刚唤醒或显示器熄灭时，遥测可能短暂报告 0 或缺失。小于 0.05 W 显示「<0.1W」；连回退字段也拿不到时显示「— W」。给几秒钟或点亮屏幕后会恢复。

</details>

<details>
<summary><b>ChargeWatt 自己耗电多少？</b></summary>

目前只有 CPU、内存和唤醒数据，无法据此准确换算耗电量。当前版本实测 60 秒 CPU 时间只增加 0.04 秒。拔电后进程仍会接收电源和唤醒通知，因此偶尔会有活动。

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

核心代码在 [ChargeWatt.swift](ChargeWatt.swift)。`make build` 构建本地签名的优化版本，`make check` 验证输入功率读取与回退、电池端功率回退、菜单文案、图标与宽度、隐藏与重建，并打印当前电池读数。

复测时关闭菜单，等待进程稳定，间隔 60 秒运行两次以下命令，对照累计 CPU 时间 `TIME`。

```sh
ps -o pid,%cpu,rss,time -p "$(pgrep -x ChargeWatt)"
```

在 macOS 27.3 上，给状态栏按钮添加文本子视图曾触发持续快照重绘。当前使用原生模板图标和 `attributedTitle`。修改显示逻辑后，可用活动监视器的「取样进程」检查是否再次出现持续重绘。
