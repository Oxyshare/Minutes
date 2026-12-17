# 纸上时钟 K3 v3.0.2

适用于 Kindle 3（Kindle Keyboard，600 × 800）。v3.0.2 在原系统中通过 KUAL 启动，不依赖 KOReader。v2.1.1 仍可作为 KOReader 插件使用。两种表盘都显示电量、中文日期和星期，支持四向旋转、每分钟局部刷新和整点全刷。时钟离线运行，可单独校时并补偿每天的走时误差，不改动 Kindle 系统时间。

[数字盘](native/preview/digital.png) · [指针盘](native/preview/analog.png) · [校时](native/preview/calibration.png) · [按键读数](native/preview/status.png)

## v3.0.2 原生版试用

已通过 Linux 主机及 ARM 用户态模拟测试，尚未做 Kindle 真机验证。需要设备已有可用的 KUAL 和原生程序运行权限。保留旧插件，两版独立安装。

1. 下载[原生安装包](K3Clock-3.0.2-install.zip?raw=1)，将其中的 `extensions/k3clock` 复制到 Kindle 盘根目录的 `extensions` 下。系统使用正常竖屏。从 v3.0.0 或 v3.0.1 升级时合并目录、覆盖同名文件并保留 settings.txt。
2. 安全弹出并断开 USB。打开 KUAL → K3Clock → Check hardware，检查结果写在 `extensions/k3clock/clock.log`。选择 Start clock 启动，Back 退出。
3. 按 T，在手机到达目标时刻时按中键对时。建议一周后再次按 T，在目标时刻按 A 对时并估算每日补偿。

正常退出后可从 `extensions/k3clock/battery.log` 取出[电量消耗日志](native/README.md#电量消耗日志)。日志按小时汇总，每 6 条批量追加，退出时补写剩余记录。

[安装与故障排查](native/README.md) · [可行性研究](native/FEASIBILITY.md) · [测试记录](native/TESTS.md) · [原生源码](native/src/) · [独立源码包](K3Clock-3.0.2-source.zip?raw=1)

## 选择版本

| 版本 | 适用场景 | 安装包 |
| --- | --- | --- |
| v3.0.2 | 批量记录电量变化和刷新统计 | [原生 ZIP](K3Clock-3.0.2-install.zip?raw=1) |
| v3.0.1 | KUAL 启动，修复首屏覆盖，表盘显示电量 | [原生 ZIP](K3Clock-3.0.1-install.zip?raw=1) |
| v3.0.0 | 首个独立原生版本，可用于回退 | [原生 ZIP](K3Clock-3.0.0-install.zip?raw=1) |
| v2.1.1 | KOReader 插件，手动对时、离线补偿、保留节能功能 | [下载 ZIP](K3Clock-2.1.1-install.zip?raw=1) |
| [v2.1.0](https://github.com/Oxyshare/Minutes/tree/k3clock-v2.1.0/K3Clock) | 回退到上次发布的版本 | [下载 ZIP](https://github.com/Oxyshare/Minutes/raw/refs/tags/k3clock-v2.1.0/K3Clock/K3Clock-2.1.0-install.zip) |
| [v2.0.0](https://github.com/Oxyshare/Minutes/tree/k3clock-v2.0.0/K3Clock) | 保留节能功能的历史版本 | [下载 ZIP](https://github.com/Oxyshare/Minutes/raw/refs/tags/k3clock-v2.0.0/K3Clock/K3Clock-Eco-install.zip) |
| [v1.0.0](https://github.com/Oxyshare/Minutes/tree/k3clock-v1.0.0/K3Clock) | 对照测试、兼容性排查或回退 | [下载 ZIP](https://github.com/Oxyshare/Minutes/raw/refs/tags/k3clock-v1.0.0/K3Clock/K3Clock-install.zip) |

查看[版本记录、各版离线安装器和回退步骤](CHANGELOG.md)及[下载文件校验值](SHA256SUMS)。

## v2.1.1 插件安装或升级

1. 退出 KOReader，用 USB 数据线连接电脑。
2. 下载[离线安装器](K3Clock-2.1.1-Setup.html?raw=1)，用新版桌面 Chrome 或 Edge 打开。选择 Kindle 盘里的 `koreader` 文件夹，核对目标后安装。也可解压[手动安装包](K3Clock-2.1.1-install.zip?raw=1)，将 `k3clock.koplugin` 放入 `koreader/plugins/`。手动升级前请把原插件移到电脑备份。
3. 安全弹出 Kindle，断开数据线，启动 KOReader，选择「工具 → 更多工具 → 纸上时钟 K3」。

### 第一次校时

按 **T**，页面预填下一个整分钟。对照手机，等标准时间到达页面上的时刻，按五向键中键同步。左右选字段，上下修改。若一周慢了 14 秒，可将「每日补偿」调至 **+2.0 秒/天**，再对时。只想改变以后的速度时按 **S**，保留当前显示时间。按 **Back** 放弃修改。

[竖屏校时预览](k3clock/preview/calibration.png) · [横屏校时预览](k3clock/preview/calibration-wide.png)

在表盘按中键切换表盘，R 或 L 旋转，F 全刷，B 查看按键时刻、补偿和电量，Back 退出。按 W 确认后可临时关闭无线，正常退出时插件会尝试恢复。

运行时会请求阻止自动锁屏。节能优化减少了绘制和屏幕复制量，未启用定时深度休眠。已通过软件模拟测试，实际续航和固件兼容性仍需真机验证。

### 插件项目资料

- [安装、按键与故障处理](k3clock/README.md)
- [设计说明](k3clock/DESIGN.md) · [测试结果和复现步骤](k3clock/TESTS.md)
- [插件源码](k3clock/k3clock.koplugin/) · [离线安装器源码](k3installer/) · [完整源码包](K3Clock-2.1.1-source.zip?raw=1)
