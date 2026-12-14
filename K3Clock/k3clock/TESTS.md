# 实现与验证记录

## 运行结构

- `main.lua` 注册工具菜单，处理 KeyPress 事件、偏好、定时器以及关闭和恢复。采用系统本地时间和已保存的校时参数，按校正后的剩余时间调度。插件通过画布旋转实现四个方向，保留 KOReader 的屏幕设置。
- `k3face.lua` 在 BB8 内存画布上绘制，交由 KOReader 转换到 Kindle 屏幕。数字盘局刷分钟的个位或两位，指针盘局刷新旧指针及轴心的包围矩形。边界按 4 像素对齐。切换和跨小时请求全刷，普通换分使用 ui 区域更新，避免触发阅读翻页累计全刷。
- `k3power.lua` 协调 PluginShare 和 powerd，仅读取及设置 preventScreenSaver。老固件不可读时的回退行为见使用说明。
- `k3art.lua` 与 `art.gray` 是图集坐标和像素数据。原始图集 1024 × 1346，约 1.31 MiB，工作画布另占约 0.46 MiB。加载时会额外产生临时字符串。没有整套字体或联网资源依赖。

## 名称与版本号

集成测试核对插件管理页与工具菜单的名称，并检查帮助页的版本号。浏览器测试核对安装页的标题、独立版本号及安装后的菜单路径。

## 走时验证

- `tools/hostclock.lua` 在 64 位 Linux 使用两个 KOReader 版本各自的 [ui/time](https://github.com/koreader/koreader/blob/v2026.07.1/frontend/ui/time.lua) 和实际系统时钟，检查实时时间、单调时钟及整秒降级。设备端仍取决于 Kindle 内核和事件循环。
- `tools/integration.lua` 通过模拟按键和系统时钟检查 T 进入、中键同步、S 只改时速、取消、重置、超时、恢复、持久化、系统跳时和异常设置。覆盖上一天闰日和下一年元旦。
- 固定非整秒起点，在每天 −60、−2、0、+2、+60 秒五档补偿下，各检查 1,440 个调度计算点，合计 7,200 个。验证计算出的延时换算回显示时间后落在整分钟起点至约 1.001 毫秒之间，容差包含浮点误差及补偿倍率。该检查不包含实际按键、系统调度与面板耗时。
- `tools/check.py` 检查四方向校时界面经反色 4 位灰度读回的画面。另用首版算法对照 3,120 帧日常表盘，确认局部绘制逻辑未退化。

## 渲染对照测试

用首版的完整渲染器 `tools/face_v1.lua` 生成参考帧。新画布与只复制局部更新后的模拟屏幕分别和参考帧逐字节比对。每个方向检查数字盘 60 帧、指针盘 720 帧，合计 3,120 帧，每个 KOReader 版本独立通过。下表为普通换分的平均矩形面积，按 4 像素对齐，剔除整点和手动操作。

| 表盘 | 首版局刷像素 | 新版局刷像素 | 请求面积减少 | 常规屏幕复制量减少 |
| --- | ---: | ---: | ---: | ---: |
| 数字竖放 | 27,978 | 22,780 | 18.58% | 95.25% |
| 数字横放 | 52,387 | 43,205 | 17.53% | 91.00% |
| 指针两种朝向 | 129,600 | 33,743 | 73.96% | 92.97% |

首版每次复制 480,000 像素后再请求局刷。新版常规换分按请求矩形复制。窗口重新露出、缓冲区变化等场景可退回整幅复制。面积减少和 CPU 时间都不能直接换算为耗电百分比。

在 x86_64 云端，以 KOReader v2026.07.1 的 Lua 绘图路径和反色 BB4 缓冲区运行竖屏 10:00 至 11:59 的 120 帧，包括两次整点绘制。首轮预热，之后交替执行两个版本三轮，取 os.clock 进程 CPU 时间的中位数。一次测试中数字盘从 287.4 ms 降至 19.1 ms，指针盘从 306.5 ms 降至 41.1 ms。该测试只覆盖绘制和缓冲区复制，不包含固件、电源管理、无线、面板或等待时间。

[Kindle 电源管理实现](https://github.com/koreader/koreader/blob/v2026.07.1/frontend/device/kindle/powerd.lua#L281-L307) 只在具备 LIPC 句柄等条件时建立 WakeupMgr。[旧固件分支](https://github.com/koreader/koreader/blob/v2026.07.1/frontend/device/kindle/device.lua#L288-L292) 说明 5.x 以前没有 liblipclua。此结论仅限 KOReader 这一路径，未对其他硬件唤醒方式作真机验证。

## 验证范围

在 LuaJIT 2.1 下分别使用 KOReader v2023.10 和 v2026.07.1 源码中的 UIManager、WidgetContainer、Key、Event、Geom 和对应 koreader-base 的 BlitBuffer。以模拟时钟、按键事件和电源服务代替真机输入输出，使用 Lua 绘图路径，未运行完整 KOReader、硬件驱动或 Kindle 固件。

| 检查 | 两版结果 |
| --- | --- |
| 两款表盘各四向，通过反色 4 位灰度缓冲区再读回 | 通过，180° 对应画面旋正后逐像素一致 |
| 每个方向 59 次非整点换分，累计 472 次 | 通过，像素差均在局刷矩形内 |
| 2026 年末 22:58:37 至次年 00:00:00 | 通过，首个定时任务间隔 23 秒，60 次局刷和 2 次全刷，日期切至 2027 年 1 月 1 日星期五 |
| 4、5、6 行月份与闰年二月 | 通过，独立核对月首、月末、高亮和空白位置 |
| 切换、双向旋转、手动全刷、挂起和恢复、重新进入、清理定时器 | 通过 |
| 模拟无线开启、取消、关闭、不可读、失败重试及退出恢复，B 按键与电量读取次数 | 通过 |
| 模拟既有常亮、申请失败、原值不可读、恢复失败、缺失图集 | 通过 |

预览为 2026 年 12 月 14 日 10:08 的软件渲染。硬件端的屏保策略、USB 供电行为、按键映射、温度和残影对实际刷新效果的影响，仍需按 README 中的步骤验证。

## 复现

在源码包解压后的 k3clock 目录运行，使用 Python 3.12、Lupa 2.8 和 Pillow 13.0.0。以下联网步骤只用于开发电脑取回公开测试依赖。

```sh
python -m pip install lupa==2.8 Pillow==13.0.0
sh tools/fetch-libs.sh /tmp/k3-old v2023.10
sh tools/fetch-libs.sh /tmp/k3-new v2026.07.1
python tools/check.py /tmp/k3-old
python tools/check.py /tmp/k3-new --bench
python tools/package.py
python ../k3installer/build.py
```

安装页测试使用 Node、Playwright、Chromium 和 unzip，执行 `node ../k3installer/check.cjs`。浏览器测试以本机地址载入页面，用浏览器私有目录代替 USB 盘，覆盖新装、重复安装、从 v1.0.0、v2.0.0 和 v2.1.0 升级及未知改动保护。未实测真实 USB 权限弹窗。

图集已包含在插件内。仅在修改字形或刻度时才需另备字体并运行 `python tools/assets.py BarlowCondensed-Medium.ttf NotoSansCJK-Regular.ttc`。字形来源为 [Barlow Condensed](https://github.com/google/fonts/tree/main/ofl/barlowcondensed) 和 [Noto Sans CJK](https://github.com/notofonts/noto-cjk)，许可说明随插件提供。

## 核对依据

- [KOReader 插件加载与外部插件设置](https://github.com/koreader/koreader/blob/v2026.07.1/frontend/pluginloader.lua)
- [Kindle 3 设备配置](https://github.com/koreader/koreader/blob/v2026.07.1/frontend/device/kindle/device.lua) 与 [3.x、4.x 按键映射](https://github.com/koreader/koreader/blob/v2026.07.1/frontend/device/kindle/event_map_kindle4.lua)
- [KeepAlive](https://github.com/koreader/koreader/blob/v2026.07.1/plugins/keepalive.koplugin/main.lua) 和 [AutoSuspend](https://github.com/koreader/koreader/blob/v2026.07.1/plugins/autosuspend.koplugin/main.lua)
- [UIManager 刷新与调度](https://github.com/koreader/koreader/blob/v2026.07.1/frontend/ui/uimanager.lua) 和 [einkfb 刷新实现](https://github.com/koreader/koreader-base/blob/6e4bc81af4e04f78d81677a323a780a71b29702a/ffi/framebuffer_einkfb.lua)
