# tools/gpt — 实验性 GPT 调整器（勿用于普通装机）

状态：**实验性、机型专属、未在公开发布前在真机复核**。改整盘分区表，出错即毁表，救砖只能 9008。

## 定位

- 只服务 OPD2413（erhai），几何参数来自本机实测，别的设备不能照抄。
- 仅用于 [docs/REPARTITION-ADVANCED.md](../../docs/REPARTITION-ADVANCED.md) 描述的 200 GiB 扩容场景。
- 普通装机不依赖本目录，也不要跑这里的任何脚本。

## 硬性护栏（任何版本都必须满足）

1. 先备份主、备两份 GPT，能 dd 写回。
2. 默认 dry-run：只打印新表项，不生成、不落盘。
3. 必须显式 `--apply`（或等价人工确认）才允许写出新镜像。
4. 只改 `userdata` / `win_media` / `win_efi`；其余表项类型 GUID、唯一 GUID、起止逐字节保留。
5. 重算条目数组 CRC32 与主/备头 CRC32，生成后自检主备一致。
6. 禁止写死分区编号定位；按类型 GUID + 容量护栏匹配。

## 红线（脚本必须拒绝触碰）

`uefi_a/b`、`xbl`、`abl`、`tz`、`super`、`vbmeta`、`misc`、B 槽、槽位属性、`recovery` 分区名。

## 落盘方式

PC 上只生成离线主备 GPT 镜像；真实落盘必须在安卓 root shell 或 PE 直读整盘环境下用 dd 完成，禁止在有未备份数据时操作。
