# ChargeWatt

macOS 13+ 菜单栏工具，Swift + AppKit + IOKit，无第三方依赖。仅充电时用系统默认文字颜色和等宽数字显示电池端瓦数，点击查看电量、预计充满时间和整机输入。菜单数据为打开时的快照。没有 Dock 图标。

## 安装和管理

需要 Apple 命令行开发工具。在本目录执行：

```sh
make build      # 按本机架构编译，-O 优化，本地临时签名
make check      # 在图形登录会话测试状态栏和真实电池数据
make install    # 安装到 ~/Applications 并启动，更新也用此命令
make uninstall  # 停止应用，删除登录项及安装副本
```

勾选「登录时启动（下次登录生效）」会创建 ~/Library/LaunchAgents/local.ChargeWatt.plist，下次登录由 launchd 执行一次 open -g。取消勾选会删除文件，不影响本次运行。重新安装保留已有设置。若系统禁用了该后台项目，请在系统设置的登录项中允许。未充电时也可在终端管理：

```sh
APP="$HOME/Applications/ChargeWatt.app"
"$APP/Contents/MacOS/ChargeWatt" --login-on
"$APP/Contents/MacOS/ChargeWatt" --login-off
pkill -x ChargeWatt
open -g "$APP"
```

## 读数和开销

启动、电源变化通知和唤醒时直接读取 AppleSmartBattery。仅在 IsCharging 为真且没有断电、满电或电池缺失标志时创建 NSStatusItem 和 4 秒定时器（容差 0.8 秒）。停止充电时移除两者，进程保留以接收通知。刷新不运行命令行工具。

电池功率 = Voltage（mV）× InstantAmperage（mA）÷ 1,000,000。电压或瞬时电流缺失、非正或越界时，依次读取 PowerTelemetryData.BatteryPower 和 BatteryData.BatteryPower（mW），仅接受有效正值。按有符号电流读取，不对放电取绝对值。状态不可用时隐藏，充电中功率无效显示横线。整机输入取 PowerTelemetryData.SystemPowerIn（mW），包含系统负载，不是适配器额定功率。电池管理器的估算时间可能滞后。不同传感器采样时间不同。

在 arm64 macOS 27.3 实测 11615 mV × 3359 mA ≈ 39.0 W，同次整机输入 55.1 W。注册表字段依机型而异，未验证 Intel。没有使用私有 SMC 用户客户端。

## 菜单栏位置与预览

菜单栏文字随系统外观调整，在本机蓝色菜单栏上显示为白色。原生状态栏按钮直接绘制 attributedTitle 并处理点击。按钮宽度取文字实测宽度向上取整再加 1 pt，系统仍会在按钮外保留间距。仅当显示文字变化时更新标题，仅当宽度变化时调整长度。

状态项使用固定 autosaveName（ChargeWatt）。创建前仅在本应用没有保存位置时，为非官方偏好键 NSStatusItem Preferred Position ChargeWatt 写入 180。移除时若系统清除该键，则恢复移除前的值。在本机 macOS 27.3 上，截图确认功率紧邻电池左侧，移除再创建后位置不变。没有改动系统电池或其他应用的位置。系统版本、可用空间和菜单栏管理工具都可能影响结果。若系统忽略该键，将使用默认位置，可按住 ⌘ 拖动调整。

验证时可在终端直接运行以下任意一条命令。若正式应用正显示，请先退出它，避免两个图标同时出现。预览禁用登录项开关，约 100 秒后自动退出，也可用 Ctrl-C 提前结束。结束后用 open -g ~/Applications/ChargeWatt.app 恢复正式运行。

```sh
BIN="$HOME/Applications/ChargeWatt.app/Contents/MacOS/ChargeWatt"
"$BIN" --preview 42                         # 模拟 42W，每 4 秒仍读取 IOKit
"$BIN" --preview 0                          # 模拟未充电，隐藏且无刷新定时器
"$BIN" --preview live --rebuild --show-menu # 真实读数，移除后重建并展开菜单
```

## 性能对比与验证

用 pmset -g batt 对照充电状态。插拔电源观察菜单栏，停充后确认图标消失。用活动监视器查看 ChargeWatt 的 CPU 和空闲唤醒次数，也可间隔一分钟重复执行：

```sh
ps -o pid,%cpu,rss,time -p "$(pgrep -x ChargeWatt)"
```

TIME 是累计 CPU 时间，RSS 单位为 KiB。系统仍可能发送通知，零轮询不代表进程绝无唤醒。

### 早期原生标题版与 Stats 的 60 秒同步采样

macOS 27.3 arm64，实际充电，正式应用与另一份模拟隐藏实例、Stats 主进程及其 WidgetsExtension 同时采样。每 5 秒记录一次，共 13 次。CPU 均值按 ps 累计 CPU 时间差除以墙钟时间计算，100% 表示一个核心。内存为 proc_pid_rusage 的平均值，空闲唤醒为 ri_pkg_idle_wkups 增量。

| 进程 | CPU 时间 | CPU 均值 | RSS MiB | 物理占用 MiB | 空闲唤醒 |
|---|---:|---:|---:|---:|---:|
| ChargeWatt 模拟隐藏 | 0.00 s | ≈0% | 24.6 | 8.0 | 0 |
| ChargeWatt 实际充电 | 0.04 s | 0.07% | 34.3 | 14.2 | 2 |
| Stats 主进程 | 3.46 s | 5.77% | 43.8 | 38.5 | 47 |
| WidgetsExtension | 0.42 s | 0.70% | 14.4 | 11.3 | 0 |
| Stats 合计 | 3.88 s | 6.47% | 58.2 | 49.9 | 47 |

ps 的累计时间精度为 0.01 秒，显示 0.00 不表示没有执行任何工作。RSS 相加可能重复计算共享页。隐藏实例保留电源通知和预览退出任务，未实际拔线。Stats 开启的监控功能更多，结果只反映本次配置和时间窗口。没有直接测量发热或耗电量。

### 菜单栏重绘回归检查

在 macOS 27.3 上，给 NSStatusBarButton 添加 NSTextField 子视图后，AppKit 持续生成状态项快照，导致 CPU 占用升高。现已移除子视图，恢复原生标题绘制。复查时在充电状态下关闭菜单，待启动稳定后记录 60 秒累计 CPU 时间差。另用 sample 对正式进程采样，检查是否持续出现状态项快照和缓存绘制调用。

修复后实测充电显示 60 秒，累计 CPU 时间从 0.09 秒增至 0.13 秒，平均占单核约 0.067%，空闲唤醒增加 5 次，物理占用约 13.2 MiB。该结果仅代表本次采样。
