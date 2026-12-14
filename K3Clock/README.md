# 纸上时钟 K3 v2.1.1

适用于已安装 KOReader 的 Kindle 3（Kindle Keyboard，600 × 800）。两种表盘都显示中文日期和星期，支持四向旋转、每分钟局部刷新和整点全刷。时钟离线运行，可单独校时并补偿每天的走时误差，不改动 Kindle 系统时间。

![数字盘与指针盘的灰度渲染预览](k3clock/preview/pair.png)

## 选择版本

| 版本 | 适用场景 | 安装包 |
| --- | --- | --- |
| v2.1.1 | 手动对时、离线补偿、保留节能功能 | [下载 ZIP](K3Clock-2.1.1-install.zip?raw=1) |
| [v2.1.0](https://github.com/Oxyshare/Minutes/tree/k3clock-v2.1.0/K3Clock) | 回退到上次发布的版本 | [下载 ZIP](https://github.com/Oxyshare/Minutes/raw/refs/tags/k3clock-v2.1.0/K3Clock/K3Clock-2.1.0-install.zip) |
| [v2.0.0](https://github.com/Oxyshare/Minutes/tree/k3clock-v2.0.0/K3Clock) | 保留节能功能的历史版本 | [下载 ZIP](https://github.com/Oxyshare/Minutes/raw/refs/tags/k3clock-v2.0.0/K3Clock/K3Clock-Eco-install.zip) |
| [v1.0.0](https://github.com/Oxyshare/Minutes/tree/k3clock-v1.0.0/K3Clock) | 对照测试、兼容性排查或回退 | [下载 ZIP](https://github.com/Oxyshare/Minutes/raw/refs/tags/k3clock-v1.0.0/K3Clock/K3Clock-install.zip) |

查看[版本记录、各版离线安装器和回退步骤](CHANGELOG.md)及[下载文件校验值](SHA256SUMS)。

## 安装或升级

1. 退出 KOReader，用 USB 数据线连接电脑。
2. 下载[离线安装器](K3Clock-2.1.1-Setup.html?raw=1)，用新版桌面 Chrome 或 Edge 打开。选择 Kindle 盘里的 `koreader` 文件夹，核对目标后安装。也可解压[手动安装包](K3Clock-2.1.1-install.zip?raw=1)，将 `k3clock.koplugin` 放入 `koreader/plugins/`。手动升级前请把原插件移到电脑备份。
3. 安全弹出 Kindle，断开数据线，启动 KOReader，选择「工具 → 更多工具 → 纸上时钟 K3」。

## 第一次校时

按 **T**，页面预填下一个整分钟。对照手机，等标准时间到达页面上的时刻，按五向键中键同步。左右选字段，上下修改。若一周慢了 14 秒，可将「每日补偿」调至 **+2.0 秒/天**，再对时。只想改变以后的速度时按 **S**，保留当前显示时间。按 **Back** 放弃修改。

[竖屏校时预览](k3clock/preview/calibration.png) · [横屏校时预览](k3clock/preview/calibration-wide.png)

在表盘按中键切换表盘，R 或 L 旋转，F 全刷，B 查看按键时刻、补偿和电量，Back 退出。按 W 确认后可临时关闭无线，正常退出时插件会尝试恢复。

运行时会请求阻止自动锁屏。节能优化减少了绘制和屏幕复制量，未启用定时深度休眠。已通过软件模拟测试，实际续航和固件兼容性仍需真机验证。

## 项目资料

- [安装、按键与故障处理](k3clock/README.md)
- [设计说明](k3clock/DESIGN.md) · [测试结果和复现步骤](k3clock/TESTS.md)
- [插件源码](k3clock/k3clock.koplugin/) · [离线安装器源码](k3installer/) · [完整源码包](K3Clock-2.1.1-source.zip?raw=1)
