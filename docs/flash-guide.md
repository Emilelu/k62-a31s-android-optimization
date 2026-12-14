# 嘉视丽 K62 线刷恢复（PhoenixSuit）

## 已准备好的文件

- 固件：`K62\firmware\A31s_KX_20141104.img`
  - 大小：793,361,408 字节（约 757 MB）
  - MD5：`075c418a2bd4ef9f5f4edd445ec3bd69`
- 工具：`K62\PhoenixSuit\PhoenixSuit_V1.09\PhoenixSuit.exe`
- 驱动：`K62\PhoenixSuit\PhoenixSuit_V1.09\Drivers\AW_Driver\usbdrv.inf`
- 原厂 recovery 备份（备用）：`K62\recovery-orig-part.img`

## 前置条件

- 一根 **双头 USB A-A 数据线**（不能是只充电线）
- Windows 需要允许安装未签名驱动；如果 PhoenixSuit 装驱动失败，先临时禁用驱动程序签名强制
- 盒子断电，A-A 线先不要插

## 步骤

1. 安装驱动（二选一）：
   - 右键 `PhoenixSuit_V1.09\PhoenixDrvInstall.exe` → 以管理员身份运行
   - 或设备管理器里手动更新驱动，指向 `Drivers\AW_Driver\usbdrv.inf`
2. 打开 `PhoenixSuit_V1.09\PhoenixSuit.exe`
3. 点 `固件` / `Browse`，选择：
   `K62\firmware\A31s_KX_20141104.img`
4. 盒子断电，A-A 线一头接电脑，一头接盒子 USB
5. 按住盒子电源键（或复位键）不放，给盒子上电
6. PhoenixSuit 提示“发现设备”后松手，点 `升级`
7. 等待进度走完，不要拔线；完成后盒子会自动重启

## 如果 PhoenixSuit 不识别

- 换电脑 USB 2.0 口，不要用 USB 3.0 Hub
- 确认 A-A 线是数据线
- 重新安装 `usbdrv.inf`，必要时禁用驱动签名强制后重装
- 盒子彻底断电 30 秒再试
- 仍不识别就用 TF 卡 + PhoenixCard 写同一个 `.img`

## 刷完后

官方 bootloader、recovery、system 会一起恢复，之前的 recovery 循环会被清掉。
盒子会回到官方 YunOS 4.4.2；`/data` 可能被清空。
