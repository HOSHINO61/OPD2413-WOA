<div align="center">

# 在一加平板 2 Pro 上运行 Windows 11 ARM64

**骁龙 8 至尊版 · Adreno 830 · 3392 × 2400 / 120 Hz**

为一加平板 2 Pro 移植的 UEFI 与 Windows 硬件驱动套件。支持原生分辨率桌面、多点触控、Adreno 图形加速和网页端 8K60 AV1 硬件解码。

[亮点](#亮点) · [显卡驱动](#显卡驱动) · [硬件支持](#硬件支持) · [安装与启动](#安装与启动) · [已知问题](#已知问题) · [常见问题](docs/FAQ.md) · [架构说明](docs/ARCHITECTURE.md) · [更新记录](CHANGELOG.md)

</div>

> **测试环境**　以下所有功能与测试项目均在 [tiny11core 25H2 ARM64](https://dn710100.ca.archive.org/0/items/tiny11_25H2/tiny11core_25H2_Oct25_arm64.iso) 上进行。推荐直接使用该系统镜像。

## 亮点

- **120 Hz 桌面**　内置双 DSI 屏幕以 3392 × 2400 输出。支持 Windows 桌面硬件合成。
- **系统级显卡驱动**　自研 Adreno 830 内核驱动和 D3D11 用户态驱动，集成自编译 Mesa Turnip。使用系统 D3D11 或 Vulkan 的应用可直接调用 GPU。
- **网页端 8K60 硬解**　Edge 可调用 Iris VPU35 播放最高 7680 × 4320、60 帧/秒的 AV1 视频。
- **首次启动自动装驱动**　触控、背光、显卡、Wi-Fi、音频等共 16 套驱动随安装流程部署。日常使用可直接通过 Windows 系统滑块调整亮度。
- **Android 和 Windows 共存**　Windows 安装在独立分区，通过 USB 临时引导 UEFI 进入；在当前布局下，正常重启默认回到 Android。

## 显卡驱动

| 组件 | 装好后能做什么 |
| --- | --- |
| 自研 `qcom_gpu.sys` + `a830_umd` | 为 Windows 桌面和 D3D11 应用提供硬件加速。已补齐传统窗口交换链的画面提交、显存驻留，以及计算着色器、曲面细分和间接绘制等能力。 |
| Mesa Turnip · Vulkan 1.4 | 为应用提供系统级 Vulkan 驱动。D3D11 与 Vulkan 均提供面向 x64 进程的 ARM64EC 原生驱动路径。 |
| Mesa Zink · OpenGL 4.6 | OpenGL 应用可通过 Vulkan 渲染。当前 x64 版 OpenGL、D3D9 和 D3D12 组件仍涉及 x64 转译。 |
| Iris VPU35 | 支持 H.264、HEVC、VP9、AV1 硬件解码。兼容的应用可通过 Windows 视频接口调用专用解码单元。 |

## 硬件支持

✅ 已支持　 🟡 部分支持　 ❌ 待适配

| 状态 | 硬件 | 当前效果 |
| :---: | --- | --- |
| ✅ | 屏幕与背光 | 3392 × 2400、120 Hz，Windows 原生亮度滑块。 |
| ✅ | 触控与按键 | 多点触控，实体音量键和电源键可用。 |
| ✅ | CPU | 支持动态调频，最高频率 4.32 GHz。 |
| ✅ | 无线与 USB | Wi-Fi、蓝牙、USB Host 和扩展坞可用，可接键鼠及 U 盘。 |
| ✅ | 音频 | 内置扬声器支持 Windows 音频输出。 |
| 🟡 | 电池与充电 | 可读电量和充电状态。扩展坞供电以 9 V 固定档为主，功率随充电器与接法变化。 |
| 🟡 | 摄像头 | 已适配前后摄像头，后摄连续自动对焦待支持。 |
| 🟡 | NPU 与传感器 | 已集成 NPU 设备驱动和传感器服务，NPU 加速需要应用支持。 |
| ❌ | 外接屏幕及原装配件 | USB-C DP / HDMI 视频输出、原装磁吸键盘、手写笔磁吸充电待适配。 |

## 安装与启动

推荐用 **GPT 或 Gemini** 引导安装。把下面这段话发给助手即可。项目维护者建议优先使用这两款助手；分区和启动方式必须以本机信息为准，任何模型都有可能判断错误。

> 请阅读 https://github.com/zlj857857-alt/onepluspad-2pro-woa 的项目说明和最新 Release，指导我在一加平板 2 Pro 上使用 Windows 11 ARM64。先确认我的机型、现有系统、分区布局和备份情况，区分首次安装与启动已有 Windows。请依据附件中的实际安装脚本给出指导，涉及格式化或写入分区时，明确指出目标并等我确认。UEFI 镜像仅用于临时引导。

**下载附件**　[UEFI 镜像、ErhaiPack 驱动套件与 SHA-256 校验清单](https://github.com/zlj857857-alt/onepluspad-2pro-woa/releases)

## 源码与发布资产

本仓库源码树只包含脚本、模块源码与文档；可执行 / 大体积二进制走 GitHub Release 分发：

- `module/erhai_winboot/` — KernelSU 模块源码（从安卓一键切进 Windows 的启动器，含 WebUI 与离线夹具）。内置的 UEFI 引导镜像不在源码树内，随模块 Release 包分发。
- `tools/avb/` — AOSP avbtool，用于给镜像补 AVB 页脚；**不随附任何签名私钥**，使用者自行生成密钥。
- `tools/gpt/` — 实验性分区表调整器，[说明见此](docs/REPARTITION-ADVANCED.md)，普通装机不要使用。
- Release 资产：UEFI 引导镜像、ErhaiPack 驱动套件、模块 zip，以及对应 SHA-256 清单。

## 已知问题

- **3D 稳定性。** 持续高负载可能出现卡顿、黑屏或硬复位，具体触发条件仍在排查。
- **游戏兼容性与架构。** 部分应用可能出现低帧或缺画。高分辨率会增加每帧的像素处理量，GPU 同步等待也会拉长帧时间；缺画的具体原因仍需按应用定位。D3D9、D3D12 和 OpenGL 的 x64 路径仍有转译开销。
- **组件版本。** 内核驱动、用户态组件和签名目录按版本配套发布，混用不同版本的组件可能导致设备无法启动。
- **快充。** 当前扩展坞场景主要协商到 9 V 固定档。原装 SUPERVOOC 需直连平板，充电器的标称功率不等于 Windows 下的实际输入功率。
- **外设。** 外接显示、磁吸键盘、笔充电和后摄连续自动对焦尚待完善，具体见[硬件支持](#硬件支持)。

## 常见问题

**下载一个 x64 游戏，需要先往游戏目录复制 DLL 吗？** 先按游戏原样启动。系统已安装 D3D11 和 Vulkan 驱动。系统默认保留 Windows 自带的 D3D11 和 DXGI 运行库，应用通过它们加载显卡驱动。D3D12 另有可选桥接组件，位于 `ErhaiPack/drivers/03_d3d12/`，供个别游戏按需使用。

**ARM64EC 是否意味着整个 x64 游戏都在原生运行？** ARM64EC 让 x64 应用能调用以 ARM 指令运行的图形驱动组件。游戏自身的 x64 代码仍由 Windows 转译，帧率取决于实际游戏、场景和分辨率。

## 参与

问题反馈、功能建议与安装求助请走 Issue 模板，提交方式与 PR 要求见[贡献指南](CONTRIBUTING.md)。第三方组件与许可说明见 [NOTICE](NOTICE.md)。

## 致谢

本项目的 Vulkan 和 OpenGL 支持使用了 Mesa 的 Turnip 与 Zink。感谢 Mesa 图形驱动社区及 Windows on Arm 设备移植社区。 [Mesa 3D Graphics Library](https://www.mesa3d.org/)
