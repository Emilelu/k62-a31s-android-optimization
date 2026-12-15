# 固件清单

镜像本体在 **`D:\K62\firmware\`**（与仓库分离存放，体积 2.1GB，不进 git）。

## 文件

```text
D:\K62\firmware\A31s_KX_20141104.img    757MB   官方 YunOS 4.2.2，最终回退用
D:\K62\firmware\K62_CLEAN.img           429MB   自制冷精简版（已验证可用）
D:\K62\firmware\QLZY_A31S_4.4.2.img     423MB   4.4.2 基础包
D:\K62\firmware\LeTian_A31S_4.4.2.img   532MB   多遥控器版
（Kodi 16.1 APK 未保留本地副本；盒子上在 /system/app/Kodi.apk，
  可用 adb pull /system/app/Kodi.apk 取回，原生库需按 docs/ 说明安装）
```

## 格式与刷写

- 全部为 Allwinner `IMAGEWTY` 格式，**PhoenixSuit 直接刷**
- PhoenixSuit 与驱动在 `D:\K62\PhoenixSuit\`
- 刷机脚本在 `D:\K62\tools\`，已适配本目录结构
  （`启动PhoenixSuit并载入*.cmd` 会自己 `cd` 到 `..\PhoenixSuit` 并加载 `..\firmware\*.img`）
- FEL 进入方式（K62 无复位孔，只有待机键）：
  蓝灯 → 按一下变红 → 长按约 5 秒变蓝 → 插 A-A 线
- 驱动：`Drivers\AW_Driver\usbdrv.inf`（`VID_1F3A&PID_EFE8`）

## 校验

```text
A31s_KX_20141104.img   075c418a2bd4ef9f5f4edd445ec3bd69
K62_CLEAN.img          0a29441202bb8f0cd6184928d87d853e
QLZY_A31S_4.4.2.img    986526344065650ca6e7e2d3a30a0008
LeTian_A31S_4.4.2.img  79588913ca771ee9b42b9f7184b87f45
```

> `K62_CLEAN.img` 是优化前的基线镜像。刷回它会覆盖 `/system/etc/` 下的
> `k62_fix.sh` 与 `k62_perf.sh`，需要重新推送（见仓库根 README）。
