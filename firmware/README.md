# 固件清单

本目录存放刷机所需的全部固件镜像。镜像体积较大，**不随仓库一起推送**，
请从下方说明的本地位置获取，或按 MD5 校验后自行上传。

## 需要镜像时的位置

以下文件在本地 `D:\K62\` 与工作区 `firmware/` 中（均为同一份）：

```text
A31s_KX_20141104.img    757MB   官方 YunOS 4.2.2，最终回退用
K62_CLEAN.img           429MB   自制冷精简版（已验证可用）
QLZY_A31S_4.4.2.img     423MB   4.4.2 基础包
LeTian_A31S_4.4.2.img   532MB   多遥控器版
Kodi-16.1.apk           59MB    Kodi 16.1，需配合 tools/ 中的原生库说明
```

## 格式与刷写

- 全部为 Allwinner `IMAGEWTY` 格式，**PhoenixSuit 直接刷**
- FEL 进入方式（K62 无复位孔，只有待机键）：
  蓝灯 → 按一下变红 → 长按约 5 秒变蓝 → 插 A-A 线
- 驱动：`AW_Driver\usbdrv.inf`（`VID_1F3A&PID_EFE8`），用 `pnputil` 以管理员安装

## 刷写脚本

见仓库根目录 `启动PhoenixSuit并载入K62_CLEAN.cmd`（以管理员身份运行）。

## 校验

刷之前务必核对 MD5（镜像在本地生成后可能因传输而变化，请以实际文件为准）：

```text
A31s_KX_20141104.img   075c418a2bd4ef9f5f4edd445ec3bd69
K62_CLEAN.img          0a29441202bb8f0cd6184928d87d853e
QLZY_A31S_4.4.2.img    986526344065650ca6e7e2d3a30a0008
LeTian_A31S_4.4.2.img  79588913ca771ee9b42b9f7184b87f45
Kodi-16.1.apk         （随 APK 自带签名，无需 MD5 核对）
```

> 注意：`K62_CLEAN.img` 是优化前的基线镜像。当前盒子上跑的是在此基础上
> 做的**运行时优化**（见 docs/），两者不冲突，刷回基线不会丢失优化脚本——
> 但 `/system/etc/k62_fix.sh` 与 `k62_perf.sh` 会被基线覆盖，需要重新推送。
