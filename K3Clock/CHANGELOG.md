# 纸上时钟 K3 版本记录

v3.0.x 使用原生安装包。v2.1.1 及更早的 KOReader 插件可选择各自的离线安装器或插件 ZIP。

| 版本 | 离线安装器 | 安装 ZIP | 源码 ZIP |
| --- | --- | --- | --- |
| v3.0.2 | KUAL 启动 | [原生包](K3Clock-3.0.2-install.zip?raw=1) | [源码](K3Clock-3.0.2-source.zip?raw=1) |
| v3.0.1 | KUAL 启动 | [原生包](K3Clock-3.0.1-install.zip?raw=1) | [源码](K3Clock-3.0.1-source.zip?raw=1) |
| v3.0.0 | KUAL 启动 | [原生包](K3Clock-3.0.0-install.zip?raw=1) | [源码](K3Clock-3.0.0-source.zip?raw=1) |
| v2.1.1 | [HTML](K3Clock-2.1.1-Setup.html?raw=1) | [安装包](K3Clock-2.1.1-install.zip?raw=1) | [源码](K3Clock-2.1.1-source.zip?raw=1) |
| [v2.1.0](https://github.com/Oxyshare/Minutes/tree/k3clock-v2.1.0/K3Clock) | [HTML](https://github.com/Oxyshare/Minutes/raw/refs/tags/k3clock-v2.1.0/K3Clock/K3Clock-2.1.0-Setup.html) | [安装包](https://github.com/Oxyshare/Minutes/raw/refs/tags/k3clock-v2.1.0/K3Clock/K3Clock-2.1.0-install.zip) | [源码](https://github.com/Oxyshare/Minutes/raw/refs/tags/k3clock-v2.1.0/K3Clock/K3Clock-2.1.0-source.zip) |
| [v2.0.0](https://github.com/Oxyshare/Minutes/tree/k3clock-v2.0.0/K3Clock) | [HTML](https://github.com/Oxyshare/Minutes/raw/refs/tags/k3clock-v2.0.0/K3Clock/K3Clock-Eco-Setup.html) | [安装包](https://github.com/Oxyshare/Minutes/raw/refs/tags/k3clock-v2.0.0/K3Clock/K3Clock-Eco-install.zip) | [源码](https://github.com/Oxyshare/Minutes/raw/refs/tags/k3clock-v2.0.0/K3Clock/K3Clock-Eco-source.zip) |
| [v1.0.0](https://github.com/Oxyshare/Minutes/tree/k3clock-v1.0.0/K3Clock) | [HTML](https://github.com/Oxyshare/Minutes/raw/refs/tags/k3clock-v1.0.0/K3Clock/K3Clock-Setup.html) | [安装包](https://github.com/Oxyshare/Minutes/raw/refs/tags/k3clock-v1.0.0/K3Clock/K3Clock-install.zip) | [源码](https://github.com/Oxyshare/Minutes/raw/refs/tags/k3clock-v1.0.0/K3Clock/K3Clock-source.zip) |

[SHA256SUMS](SHA256SUMS) 收录以上 18 个文件的校验值。请按完整文件名核对。v1.0.0 源码 ZIP 早于安装器制作，安装器源码另见[v1.0.0 安装器目录](https://github.com/Oxyshare/Minutes/tree/k3clock-v1.0.0/K3Clock/k3installer)。

## v3.0.2

- 在本地 battery.log 记录起止电量、净变化、观测时长、版本、表盘、方向、启动策略及刷新统计。另标记回升、缺失和采样中断。
- 复用已有读数，每小时汇总，每 6 条合并写入，退出时补写。单文件 256 KiB，保留一份轮换备份。详见[日志说明](native/README.md#电量消耗日志)和[模拟验证](native/TESTS.md)。

## v3.0.1

- 启动后短时检查并修复 KUAL 延迟绘制的覆盖，保留手动全刷。不会停止系统界面进程。
- 将 B 页已有的电量读数扩展至数字盘和指针盘，右上角显示电池图标与百分比。主读数不可用时尝试系统电量工具。
- 从 v3.0.0 升级时合并目录，保留原 settings.txt 即可沿用校准和方向。详见[安装说明](native/README.md)与[验证记录](native/TESTS.md)。

## v3.0.0

- 原生 C 程序通过 KUAL 启动，直接读实体按键，向 eink_fb 写入差异并请求刷新。提供只读硬件检查。无需启动 KOReader。
- 新增两次离线对时估算日补偿，保留手动对时、每日补偿、数字和指针盘、月历、四向旋转及按键时刻与电量读数。设置独立保存，无线交由原系统管理。
- [原生试用与回退](native/README.md) · [技术可行性](native/FEASIBILITY.md) · [软件测试](native/TESTS.md)。待真机验证，未启用 RTC 定时唤醒。

## v2.1.1

- 插件管理页和工具菜单统一显示「纸上时钟 K3」。安装页与帮助页只在名称之外标示版本号。
- 从 v2.1.0 升级仅更新插件元数据和菜单、帮助等界面文字。保留表盘、旋转方向和校准设置。

## v2.1.0

- T 打开支持四向显示的离线校时页。可按标准时刻对齐时分秒，也能单独修改每日补偿。B 增加按键时刻与补偿值。
- 从高精度系统时间计算下一次换分，按补偿后的时速安排更新。仍然按分钟刷新，整点全刷。
- 暂存的修改可取消，超时或挂起也会放弃。系统时间明显跳变时会重新计算补偿基准。不会更改系统时钟。
- 离线安装器兼容 v1.0.0 与 v2.0.0，跳过内容一致的文件，遇到无法识别的变更会停止。

## v2.0.0

标签 `k3clock-v2.0.0` 指向 [34104c0](https://github.com/Oxyshare/Minutes/commit/34104c0d3acc6cbff5e0bc237f0bbdcb4698c6a4)。

- 普通换分只重绘并复制变化区域。数字盘更新变化的数位，指针盘更新新旧指针所在区域。
- W 确认后临时关闭无线，B 查看运行时长与电量。默认保留设备无线设置。
- 保留 v1.0.0 的显示与按键。软件测试验证了画面一致性，真机续航尚未测量。详见[对照测试](k3clock/TESTS.md)。

## v1.0.0

标签 `k3clock-v1.0.0` 指向 [11ad57e](https://github.com/Oxyshare/Minutes/commit/11ad57e1316a1c7566f20fcb31d8a8129c4e8289)。v1.0.0 在 v2.0.0 提交后补录，使用原始交付文件归档，保留主分支原提交历史。

- 数字盘、指针盘、中文日期与星期、竖屏月历和四向旋转。
- 每分钟重绘完整内存画布并请求局刷，整点全刷。运行期间请求阻止自动锁屏，正常退出时恢复。

## KOReader 插件升级与回退

1. 先退出时钟与 KOReader，再连接电脑。将已有的 `koreader/plugins/k3clock.koplugin` 复制到电脑备份。
2. **升级到 v2.1.1** 时，使用新版安装器识别原版文件。若提示文件被修改，请将原插件目录移出 `plugins` 后安装。表盘与方向偏好沿用 KOReader 的设置。
3. **回退到历史版本** 时，将整个当前插件目录移出 `plugins`，再将目标安装包中的 `k3clock.koplugin` 复制到原位置。各版本目录同名，避免混用文件。
4. 安全弹出设备并重新启动 KOReader。升级后选择「工具 → 更多工具 → 纸上时钟 K3」，按 H 核对版本号。

## 维护约定

插件名称固定为「纸上时钟 K3」，版本号只写 v 和三段数字，功能说明写入对应版本的更新记录。标签使用 `k3clock-v主版本.次版本.修订号`。不兼容变更递增主版本，兼容的新功能递增次版本，修复递增修订号。新版本更新本页与校验清单，保留已发布标签的指向。首版为独立补录快照，可在仓库根目录直接对比两棵目录树。

```sh
git fetch origin --tags
git diff k3clock-v1.0.0 k3clock-v2.0.0 -- K3Clock/k3clock/k3clock.koplugin/
```
