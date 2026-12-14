# 实现与验证记录

## 运行结构

- `main.lua` 注册工具菜单，处理 KeyPress 事件、偏好、定时器以及关闭和恢复。采用系统本地时间，每次按剩余秒数调度。正常精度受系统时钟、整数秒和事件循环延迟影响。插件通过画布旋转实现四个方向，保留 KOReader 的屏幕设置。
- `k3face.lua` 在 BB8 内存画布上绘制，交由 KOReader 转换到 Kindle 屏幕。数字盘局刷分钟的个位或两位，指针盘局刷中心 360 × 360 区域。边界按 4 像素对齐。切换和跨小时请求全刷，普通换分使用 ui 区域更新，避免触发阅读翻页累计全刷。
- `k3power.lua` 协调 PluginShare 和 powerd，仅读取及设置 preventScreenSaver。老固件不可读时的回退行为见使用说明。
- `k3art.lua` 与 `art.gray` 是图集坐标和像素数据。原始图集 1024 × 1277，约 1.25 MiB，工作画布另占约 0.46 MiB。加载时会额外产生临时字符串。没有整套字体或联网资源依赖。

## 验证范围

在 LuaJIT 2.1 下分别使用 KOReader v2023.10 和 v2026.07.1 源码中的 UIManager、WidgetContainer、Key、Event、Geom 和对应 koreader-base 的 BlitBuffer。以模拟时钟、按键事件和电源服务代替真机输入输出，使用 Lua 绘图路径，未运行完整 KOReader、硬件驱动或 Kindle 固件。

| 检查 | 两版结果 |
| --- | --- |
| 两款表盘各四向，通过反色 4 位灰度缓冲区再读回 | 通过，180° 对应画面旋正后逐像素一致 |
| 每个方向 59 次非整点换分，累计 472 次 | 通过，像素差均在局刷矩形内 |
| 2026 年末 22:58:37 至次年 00:00:00 | 通过，首个定时任务间隔 23 秒，60 次局刷和 2 次全刷，日期切至 2027 年 1 月 1 日星期五 |
| 4、5、6 行月份与闰年二月 | 通过，独立核对月首、月末、高亮和空白位置 |
| 切换、双向旋转、手动全刷、挂起和恢复、重新进入、清理定时器 | 通过 |
| 模拟既有常亮、申请失败、原值不可读、恢复失败、缺失图集 | 通过 |

预览为 2026 年 12 月 14 日 10:08 的软件渲染。硬件端的屏保策略、USB 供电行为、按键映射、温度和残影对实际刷新效果的影响，仍需按 README 中的步骤验证。

## 复现

在源码包解压目录运行，使用 Python 3.12、Lupa 2.8 和 Pillow 13.0.0。以下联网步骤只用于开发电脑取回公开测试依赖。

```sh
python -m pip install lupa==2.8 Pillow==13.0.0
sh tools/fetch-libs.sh /tmp/k3-old v2023.10
sh tools/fetch-libs.sh /tmp/k3-new v2026.07.1
python tools/check.py /tmp/k3-old
python tools/check.py /tmp/k3-new
```

图集已包含在插件内。仅在修改字形或刻度时才需另备字体并运行 `python tools/assets.py BarlowCondensed-Medium.ttf NotoSansCJK-Regular.ttc`。字形来源为 [Barlow Condensed](https://github.com/google/fonts/tree/main/ofl/barlowcondensed) 和 [Noto Sans CJK](https://github.com/notofonts/noto-cjk)，许可说明随插件提供。

## 核对依据

- [KOReader 插件加载与外部插件设置](https://github.com/koreader/koreader/blob/v2026.07.1/frontend/pluginloader.lua)
- [Kindle 3 设备配置](https://github.com/koreader/koreader/blob/v2026.07.1/frontend/device/kindle/device.lua) 与 [3.x、4.x 按键映射](https://github.com/koreader/koreader/blob/v2026.07.1/frontend/device/kindle/event_map_kindle4.lua)
- [KeepAlive](https://github.com/koreader/koreader/blob/v2026.07.1/plugins/keepalive.koplugin/main.lua) 和 [AutoSuspend](https://github.com/koreader/koreader/blob/v2026.07.1/plugins/autosuspend.koplugin/main.lua)
- [UIManager 刷新与调度](https://github.com/koreader/koreader/blob/v2026.07.1/frontend/ui/uimanager.lua) 和 [einkfb 刷新实现](https://github.com/koreader/koreader-base/blob/6e4bc81af4e04f78d81677a323a780a71b29702a/ffi/framebuffer_einkfb.lua)
