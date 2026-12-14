# 纸上时钟 K3 · 节能版 2.0

适用于已安装 KOReader 的 Kindle 3（Kindle Keyboard，600 × 800）。两种表盘都显示中文日期和星期，支持四向旋转、每分钟局部刷新和整点全刷。时钟离线运行，使用 Kindle 系统时间。

![数字盘与指针盘的灰度渲染预览](k3clock/preview/pair.png)

## 选择版本

| 版本 | 适用场景 | 安装包 |
| --- | --- | --- |
| [2.0.0 节能版](https://github.com/Oxyshare/Minutes/tree/k3clock-v2.0.0/K3Clock) | 推荐日常使用，可从初版升级 | [下载 ZIP](https://github.com/Oxyshare/Minutes/raw/refs/tags/k3clock-v2.0.0/K3Clock/K3Clock-Eco-install.zip) |
| [1.0.0 初版](https://github.com/Oxyshare/Minutes/tree/k3clock-v1.0.0/K3Clock) | 对照测试、兼容性排查或回退 | [下载 ZIP](https://github.com/Oxyshare/Minutes/raw/refs/tags/k3clock-v1.0.0/K3Clock/K3Clock-install.zip) |

查看[版本记录、各版离线安装器和回退步骤](CHANGELOG.md)及[下载文件校验值](SHA256SUMS)。

## 安装或升级

1. 退出 KOReader，用 USB 数据线连接电脑。
2. 下载[离线安装器](K3Clock-Eco-Setup.html?raw=1)，用新版桌面 Chrome 或 Edge 打开。选择 Kindle 盘里的 `koreader` 文件夹，核对目标后安装。也可解压[手动安装包](K3Clock-Eco-install.zip?raw=1)，将 `k3clock.koplugin` 放入 `koreader/plugins/`。手动升级前请把原插件移到电脑备份。
3. 安全弹出 Kindle，断开数据线，启动 KOReader，选择「工具 → 更多工具 → 纸上时钟 K3 · 节能版」。

按中键切换表盘，R 或 L 旋转，F 全刷，B 查看电量，Back 退出。按 W 确认后可临时关闭无线，正常退出时插件会尝试恢复。

运行时会请求阻止自动锁屏。节能优化减少了绘制和屏幕复制量，未启用定时深度休眠。已通过软件模拟测试，实际续航和固件兼容性仍需真机验证。

## 项目资料

- [安装、按键与故障处理](k3clock/README.md)
- [设计说明](k3clock/DESIGN.md) · [测试结果和复现步骤](k3clock/TESTS.md)
- [插件源码](k3clock/k3clock.koplugin/) · [离线安装器源码](k3installer/) · [完整源码包](K3Clock-Eco-source.zip?raw=1)
