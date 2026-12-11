# erhai_winboot — OPD2413 进 Windows（单向）

设备：一加平板 2 Pro（OPD2413 / 板级代号 erhai / SM8750P），ColorOS 17，KernelSU root，活动槽 `_a`。
作者：ホシノ

## 做什么

点一下按钮，平板从安卓重启进 Windows 11 ARM64。**本模块只做「安卓 → Windows」，不提供回安卓的操作。**

原理一句话：这块板子只有一个能用的槽位，所以两个系统轮流用 `boot` 分区。模块先把安卓的启动区存到 `/data`，再把带自签 AVB 页脚的 UEFI 镜像写进 `boot`，校验通过后重启。存档的安卓镜像留给独立的回退工具或 PC fastboot 使用。

## 怎么用

1. KernelSU 管理器里装这个 zip，打开模块 → 界面 → 点「打开 Windows」。
2. 想更快：管理器里模块的动作按钮就是同一个操作。

第一次点会顺带把安卓启动区存档（约 200 MB 写到 `/data/adb/winboot`），之后按需刷新。

## 只写哪些分区

| 分区 | 去 Windows |
| --- | --- |
| `boot` | 写入 UEFI 镜像 |
| `init_boot` | 不动，仅存档 |
| `vendor_boot` | 不动，仅存档 |

`uefi_a/b`、`xbl_a/b`、`abl_a/b`、`tz_a/b`、`super`、`vbmeta`、`misc`、`recovery`、B 槽、槽位属性：**一律不碰**。

## 回安卓怎么办

本模块不写回安卓。存档在 `/data/adb/winboot/android/`（`boot` / `init_boot` / `vendor_boot` + `SHA256SUMS`），后续由独立的回退工具或电脑 fastboot 刷回。在 Windows 存储驱动打通之前，不要尝试在 Windows 内直写分区。

## 镜像与页脚

`files/uefi-boot.img` 是上游 `erhai-uefi-v21.img`（2,555,904 字节内核段，sha256 `bd09447e…cd4270`）加上自签 AVB hash 页脚后的结果：

- 分区名 `boot`，整盘填到 **100,663,296 字节**（正好 `boot_a` = 96 MiB）
- 算法 `SHA256_RSA2048`，自签 2048 位 RSA，rollback index 0
- 尾部 64 字节 `AVBf` 页脚 + 紧随的 vbmeta 结构
- 签名后整镜像 sha256 `da7f2ef1…454c4d`，写进了 `files/SHA256SUMS`

为什么必须有页脚：vbmeta 把 `boot` 描述成链式分区，缺页脚的镜像属于元数据畸形，**即使 BL 已解锁也会被拒**。自签页脚在解锁状态下能过，但签名与厂商密钥不一致，开机可能出现黄字/橙字警告，属预期。

重新生成（在构建 VM 或任意装了 python3 + pycryptodome + openssl 的机器）：

```
python3 avbtool.py add_hash_footer \
  --image uefi-boot.img --partition_name boot --partition_size 100663296 \
  --algorithm SHA256_RSA2048 --key erhai_winboot_avb.pem --rollback_index 0 \
  --hash_algorithm sha256 --salt <32字节hex>
```

私钥不进模块，存放在本地 `kmod/keys/`。

## 安全设计

- 写之前把 `boot` 的预镜像留在 `.pre/`，写完回读整盘 sha256 比对；不一致就自动还原预镜像并中止。这是写入中途失败的保护，不是进了 Windows 之后的回退。
- 切换开始会落 `.pending` 标记；中途断电，下次开机后脚本会拒绝新操作，提示先由 PC fastboot 刷回存档。
- 用 `flock` 保证界面和动作按钮不会同时写。
- 镜像进模块前校验 `SHA256SUMS`；大小必须与分区整盘一致；尾部必须是 `AVBf`，否则直接拒绝写入。
- 存档永远反映真实当前状态：切换前若发现存档与现网 `boot` 不符，先刷新存档再写。

## 已知限制

- **分区直写这条路还没在真机上验证过。** `fastboot boot` 内存引导已跑通并进了 Windows 桌面，但把同一镜像放进 `boot` 分区后，ABL 配给的 dtb / vendor_boot 段能否被 UEFI 正常用，属于未知。首次尝试前请确保旁边有台能跑 fastboot 的电脑，起不来就 `fastboot flash boot` 刷回存档。
- 本模块解决「安卓 → Windows」，不解决「Windows → 安卓」。
- 默认开机可能弹 BL 解锁警告页，属正常。

## 命令

```
winboot info      槽位、镜像、页脚、存档、当前 boot 状态；不写东西
winboot save      存档当前安卓启动区
winboot win       存档（必要时）→ 写 UEFI → 校验 → 重启
```

选项：`--no-reboot`、`--dry-run`、`--store DIR`。

## 目录

```
/data/adb/winboot/android/      安卓启动区存档（boot/init_boot/vendor_boot + SHA256SUMS）
/data/adb/winboot/journal.log   操作日志
/data/adb/winboot/.pending       未收尾的切换标记
```
