# 纸上时钟 K3 v3.0.0 技术可行性

## 范围和结论

依据前期《规划并实现 Kindle 3 电子钟》版本路线，3.0 改为在 Kindle Keyboard 原固件的 Linux 上运行独立 C 程序，直接控制墨水屏和实体键。保留 2.1.1 插件供回退。3.1 的 RTC 定时深睡需要另做实机试验。

**可以进入原生开发和真机试用阶段。** 前提是设备已有运行第三方本机程序的入口和设备权限，例如已可用的 KUAL。原厂未开放执行权限的设备不能只靠复制 ZIP 运行。无需安装或运行 KOReader。当前只有云端 Linux，以下是接口和模拟验证结论。

| 问题 | 开发前核查 | 选择和风险 |
| --- | --- | --- |
| ARM 兼容性 | Zig 0.13.0 的 C 编译器生成 ARM EABI5、v5TE 软浮点静态程序。在 QEMU 10.0.13 的 arm1136 上运行，成功读取实时时钟，输入事件结构为 16 字节。 | 避免依赖固件动态库。musl 源码在 clock_gettime64 返回 ENOSYS 时回退旧系统调用。QEMU 用户态使用宿主内核，仍需测试原机旧内核。 |
| 显示 | [设备初始化与型号识别](https://github.com/koreader/koreader/blob/v2026.07.1/frontend/device/kindle/device.lua#L1264-L1280)、[帧缓冲格式](https://github.com/koreader/koreader-base/blob/6e4bc81af4e04f78d81677a323a780a71b29702a/ffi/framebuffer_linux.lua#L125-L150)、[刷新结构](https://github.com/koreader/koreader-base/blob/6e4bc81af4e04f78d81677a323a780a71b29702a/ffi/einkfb_h.lua)与[矩形调用](https://github.com/koreader/koreader-base/blob/6e4bc81af4e04f78d81677a323a780a71b29702a/ffi/framebuffer_einkfb.lua) | 检查型号、eink_fb、4 位反色灰度、分辨率和行跨度，内存映射后用 18141 提交矩形。未知布局拒绝写屏。 |
| 输入和启动 | [3.x 按键表](https://github.com/koreader/koreader/blob/v2026.07.1/frontend/device/kindle/event_map_kindle4.lua)、[KUAL 菜单示例](https://github.com/koreader/koreader/blob/v2026.07.1/platform/kindle/extensions/koreader/menu.json)及[旧固件启动流程](https://github.com/koreader/koreader/blob/v2026.07.1/platform/kindle/koreader.sh#L302-L355) | 扫描 evdev 的按键能力，独占相关键盘，退出释放。保留系统服务，备份并恢复原画面。不停止 cvm 或 volumd，原系统通知仍可能重绘，需实测。 |
| 走时 | v2.1.1 在两套上游库上各通过 7,200 个换分点测试。阻塞等待可直接用 Linux poll。 | 按每次读到的校正时间算下一个边界，区分调度误差、晶振漂移与面板延迟。两次人工同步可估计近似线性漂移。默认离线，避免依赖网络、修改系统时间或无线状态。 |
| 电源 | [旧固件缺少 liblipclua](https://github.com/koreader/koreader/blob/v2026.07.1/frontend/device/kindle/device.lua#L271-L295)，[RTC 接口](https://github.com/koreader/koreader/blob/v2026.07.1/frontend/device/kindle/powerd.lua#L249-L307)受电源状态约束。 | 3.0 使用 powerd 常亮请求和阻塞等待。不能由此推断硬件不支持 RTC，也不能推断移除阅读器后续航必然改善。 |

## 实机放行条件

先运行只读硬件检查，核对屏幕、键盘、时区和常亮属性，再短时启动，验证按键、退出恢复、整点、午夜与独立校时。对照标准时钟记录至少一周误差，补偿后再次独立观测。与插件版在相同无线状态、温度、表盘和电池起点下做等时对照。RTC 后续须另测可用接口、唤醒提前量、屏保覆盖、连续唤醒成功率、退出和切换能耗。本版不写 RTC，不主动挂起。
