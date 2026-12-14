# 纸上时钟 K3 · 初版 1.0.0

这是 Kindle Keyboard 的 KOReader 离线时钟初版。支持数字盘、指针盘、年月日和中文星期。每分钟更新，整点请求全刷。使用时请求防止自动锁屏。

![数字与指针表盘](k3clock/preview/pair.png)

## 下载与使用

- [离线安装器](K3Clock-Setup.html?raw=1) · [手动安装包](K3Clock-install.zip?raw=1) · [首版源码包](K3Clock-source.zip?raw=1)
- [安装说明](k3clock/README.md) · [设计说明](k3clock/DESIGN.md) · [验证记录](k3clock/TESTS.md)
- [插件源码](k3clock/k3clock.koplugin/) · [安装器源码及测试](k3installer/)

退出 KOReader 后连接电脑。用新版桌面 Chrome 或 Edge 打开下载的离线安装器，选择 Kindle 盘中已有的 `koreader` 文件夹。手动安装时，将安装包里的 `k3clock.koplugin` 放到 `koreader/plugins/`。如果已安装其他版本，先将原插件目录移到电脑备份。

安全弹出设备后，打开 KOReader 的「工具 → 更多工具 → 纸上时钟 K3」。中键切换表盘，R / L 旋转，F 全刷，Back 退出。

## 归档说明

本快照在节能版提交后补录。三个下载文件沿用首版原件。首版源码包形成于离线安装器之前，安装器源码另存于本标签的 `k3installer/`。浏览器测试已改为相对路径，方便检出后运行。运行代码与安装包均未修改。

初版每分钟重绘完整内存画布。若追求更少的绘制和屏幕复制，可查看[节能版](https://github.com/Oxyshare/Minutes/tree/k3clock-v2.0.0/K3Clock)。两版都需要在真机上确认续航与自动锁屏行为。
