<p align="center">
  <img src="artwork/mark.png" width="88" alt="ChargeWatt 标志">
</p>
<h1 align="center">ChargeWatt</h1>
<p align="center">
  <b>看一眼菜单栏，就知道充电器正在送进来多少瓦。</b><br>
  默认紧凑瓦数 · 可选插头图标 · 原生 Swift · 无第三方依赖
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
  <img src="artwork/menu-bar.png" width="800" alt="ChargeWatt 当前构建真实截图：菜单栏默认只显示紧凑的 55W，紧邻系统电池图标">
  <br><sub>当前构建截图：默认不显示插头图标，只保留紧凑瓦数</sub>
</p>

## 功能

- **显示充电器的实际输入功率。** 只要接着外部电源就显示，不管电池是在充电、已充满还是暂停充电；拔掉电源才隐藏。它读的是系统遥测里的整机输入（`SystemPowerIn`），包含屏幕和芯片的耗电，不是电池端功率，也不是充电器的额定瓦数。
- **默认只显示紧凑瓦数。** 菜单栏不显示插头图标，宽度按文字实际排版收紧；需要时可在菜单里勾选「显示插头图标」，立即切换为竖向插头 + 瓦数。
- **点开看详情。** 展开菜单能看到带小数的整机输入、电量与状态；正在充电时，再额外显示电池端实际充入的功率和预计充满时间。
- **记录本次接电峰值。** 当前输入下方显示「本次最高输入」，保留一位小数；从接电到拔电取最大值，重启应用不会清零，拔电后自动重置。无法取得有效输入时显示「—」。
- **低占用。** 接电时约每 4 秒刷新一次，数值没变就不重绘；拔电后移除状态项和定时器，只等待系统通知。没有 Dock 图标。

## 快速安装

当前版本 **v1.3.1** 提供 Apple Silicon（arm64）DMG，要求 macOS 13 或更高版本。

1. 从 [GitHub Release 下载 ChargeWatt-1.3.1.dmg](https://github.com/ybyllc/ChargeWatt/releases/download/v1.3.1/ChargeWatt-1.3.1.dmg)。
2. 打开 DMG，将 `ChargeWatt.app` 拖入 `Applications`。
3. 从「应用程序」打开 ChargeWatt。应用使用本地 ad-hoc 签名；若首次打开时提示无法验证开发者，确认下载来源可信后，可在 Finder 中右键点应用并选择「打开」，再在「系统设置 → 隐私与安全性 → 安全性」中允许打开。也可在确认来源后使用 `xattr -dr com.apple.quarantine /Applications/ChargeWatt.app` 移除下载隔离属性后再打开。

也可以从源码构建。此方式需要 Apple 命令行开发工具；若尚未安装，先运行 `xcode-select --install`。在已登录桌面的 Mac 上打开终端，运行以下命令。

```sh
git clone https://github.com/ybyllc/ChargeWatt.git
cd ChargeWatt
make check
make install
```

应用会安装到 `~/Applications/ChargeWatt.app` 并启动。**只要接着电源，菜单栏电池图标左侧就会出现紧凑瓦数；拔掉电源自动隐藏。** 更新时在项目目录运行 `git pull --ff-only && make install`。

## 使用

点击瓦数查看打开菜单时的读数：菜单栏取整显示，菜单里保留一位小数和更多细节。当前输入下方的「本次最高输入」记录这次接电期间的最大有效输入；即使应用退出重开，只要仍接着电就会继续保留，拔电后清零，下次接电重新统计。菜单里的「显示插头图标」默认关闭，勾选后会立即在数字前显示竖向插头；偏好保存在 `ShowPlugIcon`，重启后仍会保留。勾选「登录时启动」后，下次登录由用户级 LaunchAgent 启动应用。取消勾选会删除登录项，当前进程继续运行。选择「退出 ChargeWatt」可结束本次运行。

<p align="center">
  <img src="artwork/menu.png" width="560" alt="ChargeWatt 当前构建真实截图：默认无插头图标，菜单显示充电器输入 55.0 W、本次最高输入 55.0 W、电量 90% · 充电中、电池充入 42.0 W、约 60 分钟充满，显示插头图标未勾选">
  <br><sub>默认状态：菜单栏只有瓦数；展开后可见充电器输入与仅充电时出现的电池端功率</sub>
</p>

需要图标时，勾选「显示插头图标」即可，无需重启：

<p align="center">
  <img src="artwork/menu-with-icon.png" width="560" alt="ChargeWatt 当前构建真实截图：菜单栏显示竖向插头图标和 55W，菜单里显示插头图标已勾选">
  <br><sub>可选状态：竖向模板插头 + 紧凑瓦数</sub>
</p>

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
| `"$BIN" --preview 55 --preview-charging` | 模拟「充电中、输入 55W、本次最高 55W、电池充入 42W、约 60 分钟充满」 |
| `"$BIN" --preview 5 --preview-peak 55` | 模拟当前仅 5W、本次接电峰值仍为 55W |
| `"$BIN" --preview 0` | 模拟拔掉电源后隐藏并重置峰值 |
| `"$BIN" --preview live --rebuild --show-menu` | 使用真实读数，移除并重建状态项，并展开菜单 |

预览是单独的进程，不会改动真实电源状态。如果正式应用已显示，先退出它可避免重复图标。预览禁用登录项和插头图标开关，约 100 秒后退出，也可按 Ctrl-C 提前结束。用 `open -g ~/Applications/ChargeWatt.app` 恢复正式运行。

</details>

## 和 Stats 对比

| 你想看什么 | 适合的工具 |
| --- | --- |
| 只想在菜单栏看充电器实际输入了多少瓦 | ChargeWatt |
| 还要同时监控 CPU、内存、网络等系统指标 | [Stats](https://github.com/exelban/stats) |

### 本机实测

**当前版本（1.3.1，默认无图标）单独复测** · macOS 27.3、Apple Silicon，真实接电未充电状态，连续 60 秒：累计 CPU 时间从 `0:00.11` 增加到 `0:00.15`，即 **+0.04 秒**，平均约占单核 **0.067%**；`ps` RSS 从 **30,064 KiB** 变为 **15,872 KiB**（约 **29.4–15.5 MiB**）。测试期间使用 `caffeinate` 防止休眠，进程始终只有 1 个。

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
4. **跟踪并持久化本次接电峰值。** 首次确认 `ExternalConnected` 时开始新会话，在定时器、电源通知和唤醒读取中更新最大有效 `inputWatts`。会话状态与峰值分别保存在 `SessionActive`、`SessionPeakWatts`，仅在刷新且峰值变化时写入；重启后仍接着电就继续原会话，拔电则清除。预览不写入真实偏好。
5. **按需更新界面。** 用 AppKit 原生按钮的 `attributedTitle` 显示等宽数字，不接受任何自定义子视图。默认无图标，宽度为 `ceil(text.width)`；可选图标使用 `powerplug.portrait.fill`（缺失时回退 `powerplug.fill`）、11 pt semibold 模板图像，宽度按原生单元格所需空间计算。只有显示内容变化时才更新，不启动外部命令。菜单内容复用最近一次实际显示的读数，打开菜单时不会跳数。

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
<summary><b>「本次最高输入」什么时候清零？</b></summary>

从检测到接电开始统计，直到拔电后清除；期间退出并重新打开 ChargeWatt 不会清零。它取的是系统每次报告的有效输入最大值，不是充电器额定功率。若系统暂时没有有效数据，该行显示「—」，已有峰值不会被无效读数覆盖。

</details>

<details>
<summary><b>为什么显示的瓦数远低于充电器上标的 60W / 65W？</b></summary>

充电器外壳标的是额定最大输出能力，实际送来多少取决于 Mac 当下的负载和电池的充电阶段。插电但不充电、或者电池快满时，读数明显偏低是正常的；只有重负载叠加低电量快充时才会接近额定值。

</details>

<details>
<summary><b>插头图标去哪里了？如何开启？</b></summary>

1.2 起默认只显示紧凑瓦数，不再自动显示插头。点开菜单勾选「显示插头图标」即可立即启用竖向插头；偏好会保存，下次启动继续生效。取消勾选即可恢复最窄的无图标状态。

</details>

<details>
<summary><b>拔掉电源后为什么瓦数消失了？</b></summary>

用电池供电时没有「充电器输入」可言，应用会移除状态项并停掉定时器，等系统电源通知再恢复，这样不占菜单栏空间也不耗电。

</details>

<details>
<summary><b>为什么读数偶尔变成「0W」或「— W」？</b></summary>

系统刚唤醒或显示器熄灭时，遥测可能短暂报告 0 或缺失。低于 0.05 W 直接显示「0W」，菜单详情统一显示「0.0 W」；连回退字段也拿不到时显示「— W」。给几秒钟或点亮屏幕后会恢复。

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

核心代码在 [ChargeWatt.swift](ChargeWatt.swift)。`make build` 构建本地签名的优化版本，`make check` 在隔离的 `UserDefaults` 套件中验证输入功率读取与回退、电池端功率回退、菜单文案、图标开关与宽度、隐藏与重建，并覆盖峰值统计、拔电重置、接电重启恢复、无效输入回退和预览隔离，最后打印当前电池读数。

本机在 macOS 27.3、Retina @2x 下对 `42W` 预览状态做了像素测量（可见内容宽，不含系统项间距）：

| 版本与状态 | 内容宽度 | 到系统电池图标左缘的间隙 |
| --- | ---: | ---: |
| 1.1 · 默认横向插头 | 92 px / 46.0 pt | 33 px / 16.5 pt |
| 1.2 · 默认无图标 | 57 px / 28.5 pt | 34 px / 17.0 pt |
| 1.2 · 可选竖向插头 | 81 px / 40.5 pt | 37 px / 18.5 pt |

无图标状态比 1.1 少占约 35 px（17.5 pt）；竖向插头开启后仍比 1.1 窄约 11 px（5.5 pt）。截图放大检查确认 `42W` 的 `W` 没有被裁切。

复测时关闭菜单，等待进程稳定，间隔 60 秒运行两次以下命令，对照累计 CPU 时间 `TIME`。

```sh
ps -o pid,%cpu,rss,time -p "$(pgrep -x ChargeWatt)"
```

在 macOS 27.3 上，给状态栏按钮添加文本子视图曾触发持续快照重绘。当前只使用原生 `attributedTitle` 和可选的模板图标，没有自定义子视图。修改显示逻辑后，可用活动监视器的「取样进程」检查是否再次出现持续重绘。
