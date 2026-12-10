# 工作原理

## 启动方式

平板原厂引导链保持不变。UEFI 镜像以 `fastboot boot` 的形式从内存加载，不写入任何分区，因此不会改动 Android 的原厂启动分区，正常重启仍回到 Android。

```
原厂 XBL → ABL → fastboot boot erhai-uefi-v21.img（内存加载）
                        ↓
              UEFI 初始化显示、内存、PCIe
                        ↓
                  Windows 引导管理器
                        ↓
               Windows 11 ARM64（独立分区）
```

Windows 安装在与 Android 并列的独立分区上，由 UEFI 提供引导。系统文件与用户数据在重启后保留。

## 图形栈

Windows 的显示路径自下而上分四层：

| 层次 | 组件 | 职责 |
| --- | --- | --- |
| 应用层 | 任意 D3D11 / Vulkan / OpenGL 应用 | 通过 Windows 标准图形接口提交绘制指令 |
| 用户态驱动 | `a830_umd` | 把 D3D11 调用翻译为 Vulkan 命令，管理资源与管线 |
| 内核驱动 | `qcom_gpu.sys` | 显存管理、命令调度、显示控制器配置、视频硬件通道 |
| 硬件 | Adreno 830 / Iris VPU35 | 实际执行渲染与编解码 |

Vulkan 由 Mesa Turnip 提供，OpenGL 经 Mesa Zink 转到 Vulkan。D3D11 与 Vulkan 都提供面向 x64 进程的 ARM64EC 驱动路径：x64 应用自身仍由 Windows 转译执行，但图形驱动部件以 ARM 指令原生运行。

## 显示输出

内置屏由两组显示控制器驱动，以原生 3392 × 2400、120 Hz 输出。桌面合成由系统 DWM 完成，驱动向 DWM 暴露多平面叠加与直出扫描能力，减少一次额外的内存拷贝。

## 视频解码

视频解码走内核暴露的硬件通道，把解码任务提交给 Iris VPU35。解码结果通过共享表面交给应用，内核负责地址映射与同步。这条路径同时服务于系统播放器（Media Foundation）与浏览器的硬件解码接口。

## 驱动套件结构

```
ErhaiPack/
  drivers/01_core/    基础驱动：地址转换、触控、背光、按键、无线
  drivers/02_suite/   功能驱动：显卡、调频、音频、电源、蓝牙、传感器、相机、NPU
  drivers/03_d3d12/   可选 D3D12 桥接组件，不随安装流程装入系统目录
  firmware/           GPU 与无线固件
  certs/              公钥证书，用于验证驱动签名
  tools/              背光工具与系统配置脚本
  zh_patch/           简体中文语言资源
```

## 为什么部分组件不装进系统目录

D3D12 桥接组件与 DXVK 类转译层都不覆盖 `C:\Windows\System32` 下的系统文件。原因是系统自带的图形运行库同时被桌面合成、浏览器 GPU 进程与沙箱应用使用，替换会破坏签名校验并影响这些进程。因此这类组件只在需要时放入具体应用的目录。
