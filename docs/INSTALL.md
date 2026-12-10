# 安装与启动

本文只说明流程与关键判断点，不作为逐条操作的照抄清单。**分区编号、容量和写入目标必须以你自己设备的实际分区表为准。**

## 前置条件

- 一加平板 2 Pro（`erhai`），已解锁 Bootloader
- USB 数据线，以及一台可以执行 `fastboot` 的主机
- 带 UFS 驱动的 ARM64 WinPE 启动介质
- Windows 11 ARM64 镜像，推荐 [tiny11core 25H2 ARM64](https://dn710100.ca.archive.org/0/items/tiny11_25H2/tiny11core_25H2_Oct25_arm64.iso)；本项目全部测试均在该系统上进行
- 至少 65 GB 可用空间用于 Windows 分区

## 首次安装

安装过程分四步：确认分区、准备 U 盘、在 WinPE 中写入、首次引导完成配置。

1. **确认分区。** 分区编号因机型容量与既有系统布局而异，必须先读取本机分区表再动手。需要为 Windows 准备一个 FAT32 的 EFI 系统分区和一个 NTFS 的 Windows 分区，二者从内置存储中划出。
2. **准备 U 盘。** 把 `ErhaiPack` 整个目录放在 U 盘根目录，把 Windows ARM64 的 ISO、`install.wim` 或 `install.esd` 放在根目录或 `ErhaiPack` 内。
3. **在 WinPE 中写入。** 运行 U 盘上的 `ErhaiPack\INSTALL_WIN11.cmd`，按屏幕提示核对目标 EFI 与 Windows 分区，确认容量无误后再输入确认写入。
4. **首次引导。** 让平板进入 fastboot，在主机上执行：

   ```sh
   fastboot devices
   fastboot boot uefi/erhai-uefi-v21.img
   ```

   首次启动会自动导入测试签名证书、部署固件并安装驱动套件。安装完成后建议重启一次，再次通过上述命令引导。

## 日常进入 Windows

已安装过 Windows 的情况下，每次进入都只需要这一条命令：

```sh
fastboot boot uefi/erhai-uefi-v21.img
```

`fastboot boot` 是内存引导，不会写入引导分区。Windows 中的文件与设置在独立分区上，不受影响。

## 常见判断点

**为什么要保留测试签名模式。** 套件内的驱动使用项目自签名证书，Windows 默认拒绝加载未受信任的驱动签名。安装脚本会开启测试签名并导入公钥证书，关闭后驱动将无法加载。

**为什么 UEFI 镜像不要 flash。** 该镜像是为内存引导准备的，写入引导分区会覆盖原厂引导记录，影响回退到 Android 的能力。

**分区号为什么不能照抄别人的。** 不同容量与既有系统布局会让分区编号整体偏移，写错目标会破坏原有系统。

## 遇到问题时

安装或启动失败时，请用仓库的「安装或启动求助」模板提交信息，并按模板填写卡住的步骤、分区布局与镜像版本。缺少这些信息无法判断问题出在哪一步。
