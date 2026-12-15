# 嘉视丽 K62 线刷恢复（PhoenixSuit）

## 文件位置

```text
固件    D:\\K62\\firmware\\A31s_KX_20141104.img     757MB  官方 YunOS 4.2.2
工具    D:\\K62\\PhoenixSuit\\PhoenixSuit.exe       PhoenixSuit V1.09
驱动    D:\\K62\\PhoenixSuit\\Drivers\\AW_Driver\\usbdrv.inf
脚本    D:\\K62\\tools\\启动PhoenixSuit并载入固件.cmd
```

`A31s_KX_20141104.img` 的 MD5 是 `075c418a2bd4ef9f5f4edd445ec3bd69`，
刷之前先核对（`certutil -hashfile A31s_KX_20141104.img MD5`）。

## 前置条件

- 一根**双头 USB A-A 数据线**（不能是只充电的线）
- Windows 允许安装未签名驱动；装不上时先临时禁用驱动程序签名强制
- 盒子断电，A-A 线先不要插

## 步骤

1. 安装驱动（二选一）：
   - 管理员运行 `D:\K62\tools\安装FEL驱动.cmd`
     （内部执行 `pnputil /add-driver ...\usbdrv.inf /install`）
   - 或设备管理器手动更新驱动，指向 `Drivers\AW_Driver\usbdrv.inf`

2. 打开 PhoenixSuit：管理员运行 `D:\K62\tools\打开PhoenixSuit.cmd`
   （或直接跑 `PhoenixSuit.exe`）

3. 点「固件」，选择 `D:\K62\firmware\A31s_KX_20141104.img`

4. **进 FEL**。K62 没有复位孔，只能用左下角待机键：

   ```text
   蓝灯 → 按一下（变红）→ 长按约 5 秒（变蓝）→ 此时插双头 USB A-A 线
   ```

   参考图：[ly313_flash_mode.jpg](ly313_flash_mode.jpg)

5. PhoenixSuit 提示「发现设备」后点「升级」

6. 等进度走完，**不要拔线**；完成后盒子自动重启

7. 首次启动等 5–10 分钟，不要中途断电

## 如果 PhoenixSuit 不识别

- 换电脑 USB 2.0 口，不要接 USB 3.0 Hub
- 确认 A-A 线是数据线
- 设备管理器里看有没有 `VID_1F3A&PID_EFE8` 的设备；有但带感叹号说明驱动没装好
- 重装 `usbdrv.inf`，必要时禁用驱动签名强制
- 盒子彻底断电 30 秒再试
- 仍不识别：用 TF 卡 + PhoenixCard 写同一个 `.img`（K62 无 TF 槽，此路不通，
  只能反复试 A-A 线和 USB 口）

## 刷完之后

官方 bootloader / recovery / system 会一起恢复，之前的 recovery 循环被清掉，
盒子回到官方 YunOS 4.2.2，`/data` 会被清空。

刷回基线镜像会覆盖 `/system/etc/` 下的 `k62_fix.sh` 与 `k62_perf.sh`，
需要按仓库根 README 重新推送。

## 各镜像用途

| 镜像 | 用途 |
|---|---|
| `A31s_KX_20141104.img` | 官方原厂，**最终回退** |
| `K62_CLEAN.img` | 自制冷精简 4.4.2（已验证可用） |
| `QLZY_A31S_4.4.2.img` | 4.4.2 基础包，`K62_CLEAN` 由它改来 |
| `LeTian_A31S_4.4.2.img` | 多遥控器版，备用 |

一键刷机脚本在 `D:\K62\tools\`：`启动PhoenixSuit并载入{K62_CLEAN,QLZY,LeTian,固件}.cmd`
