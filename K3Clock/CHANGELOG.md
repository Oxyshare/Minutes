# 纸上时钟 K3 版本记录

主分支保留节能版。每个版本使用独立的 Git 附注标签。下表的下载链接固定到对应标签，安装时只需选择离线安装器或插件 ZIP 其中之一。

| 版本 | 离线安装器 | 插件 ZIP | 源码 ZIP |
| --- | --- | --- | --- |
| [2.0.0 节能版](https://github.com/Oxyshare/Minutes/tree/k3clock-v2.0.0/K3Clock) | [HTML](https://github.com/Oxyshare/Minutes/raw/refs/tags/k3clock-v2.0.0/K3Clock/K3Clock-Eco-Setup.html) | [安装包](https://github.com/Oxyshare/Minutes/raw/refs/tags/k3clock-v2.0.0/K3Clock/K3Clock-Eco-install.zip) | [源码](https://github.com/Oxyshare/Minutes/raw/refs/tags/k3clock-v2.0.0/K3Clock/K3Clock-Eco-source.zip) |
| [1.0.0 初版](https://github.com/Oxyshare/Minutes/tree/k3clock-v1.0.0/K3Clock) | [HTML](https://github.com/Oxyshare/Minutes/raw/refs/tags/k3clock-v1.0.0/K3Clock/K3Clock-Setup.html) | [安装包](https://github.com/Oxyshare/Minutes/raw/refs/tags/k3clock-v1.0.0/K3Clock/K3Clock-install.zip) | [源码](https://github.com/Oxyshare/Minutes/raw/refs/tags/k3clock-v1.0.0/K3Clock/K3Clock-source.zip) |

[SHA256SUMS](SHA256SUMS) 收录以上六个文件的校验值。请按完整文件名核对。初版源码 ZIP 早于安装器制作，安装器源码另见[初版安装器目录](https://github.com/Oxyshare/Minutes/tree/k3clock-v1.0.0/K3Clock/k3installer)。

## 2.0.0 · 节能版

标签 `k3clock-v2.0.0` 指向 [34104c0](https://github.com/Oxyshare/Minutes/commit/34104c0d3acc6cbff5e0bc237f0bbdcb4698c6a4)。

- 普通换分只重绘并复制变化区域。数字盘更新变化的数位，指针盘更新新旧指针所在区域。
- W 确认后临时关闭无线，B 查看运行时长与电量。默认保留设备无线设置。
- 保留初版的显示与按键。软件测试验证了画面一致性，真机续航尚未测量。详见[对照测试](k3clock/TESTS.md)。

## 1.0.0 · 初版

标签 `k3clock-v1.0.0` 指向 [11ad57e](https://github.com/Oxyshare/Minutes/commit/11ad57e1316a1c7566f20fcb31d8a8129c4e8289)。首版在节能版提交后补录，使用原始交付文件归档，保留主分支原提交历史。

- 数字盘、指针盘、中文日期与星期、竖屏月历和四向旋转。
- 每分钟重绘完整内存画布并请求局刷，整点全刷。运行期间请求阻止自动锁屏，正常退出时恢复。

## 升级与回退

1. 先退出时钟与 KOReader，再连接电脑。将已有的 `koreader/plugins/k3clock.koplugin` 复制到电脑备份。
2. **升级到 2.0.0** 时，可以使用节能版安装器识别原版文件。若提示文件被修改，请将原插件目录移出 `plugins` 后安装。表盘与方向偏好沿用 KOReader 的设置。
3. **回退到 1.0.0** 时，将整个节能版插件目录移出 `plugins`，再将初版安装包中的 `k3clock.koplugin` 复制到原位置。两版目录同名，避免混用文件。
4. 安全弹出设备并重新启动 KOReader，检查「工具 → 更多工具」中的名称。初版显示「纸上时钟 K3」，2.0.0 显示「纸上时钟 K3 · 节能版」。

## 维护约定

标签使用 `k3clock-v主版本.次版本.修订号`。不兼容变更递增主版本，兼容的新功能递增次版本，修复递增修订号。新版本更新本页与校验清单，保留已发布标签的指向。首版为独立补录快照，可在仓库根目录直接对比两棵目录树。

```sh
git fetch origin --tags
git diff k3clock-v1.0.0 k3clock-v2.0.0 -- K3Clock/k3clock/k3clock.koplugin/
```
