# 嘉视丽 K62 (Allwinner A31s) 优化

## 硬件

```text
SoC:      Allwinner A31s (sun6i), 4x Cortex-A7 @ 1.008GHz
RAM:      1GB DDR3 (可用 843MB)
NAND:     8GB (system 756MB / data 1009MB / cache 504MB / sdcard 4.2GB)
WiFi:     RTL8189ES
Board:    LY313-v3.1
```

## 当前系统

```text
Android 4.4.2 (KOT49H)
基础包:   QLZY_A31S_4.4.2
内核:     3.3.0 (2015-09-12)
型号:     INPHIC_I9E  (必须保持，否则 YunOS 弹「激活失败 原因19」)
ADB:      192.168.31.97:5555
Root shell: 192.168.31.97:12345（root，不依赖 ADB）
```

完整时间线见 [K62-full-log.md](K62-full-log.md)。

## 已做的优化

### 1. CPU 性能（关键，有实测数据）

原厂 `fantasys` governor 的行为**不是**满载运行：

```text
空闲:   360MHz, 2 核
负载:   720MHz 封顶, 20 秒后掉回 2 核
```

改成 `ondemand` + `min=max=1008000` 后：

```text
空闲:   1008000MHz
满载:   1008000MHz, 4 核全在线, 持续 40 秒无退化
```

实测依据 `time_in_state`（各频率累计时间，单位 10ms）：

| governor | 360000 | 720000 | 1008000 |
|---|---|---|---|
| fantasys 空闲 | 14482 | 560 | 2215 |
| fantasys 满载 30s | 15840 | 2398 | 2215（没涨） |
| ondemand 满载 40s | — | — | 持续增长 |

**注意**：`scaling_max_freq` 显示 720000 是 fantasys 的假象，真实上限是
`cpuinfo_max_freq=1008000`。判断性能**只认 `time_in_state`**，不要看
`scaling_max_freq`。

写 `max_cpu_lock` / `hotplug_lock` / `max_power` 会让 cpu0 掉线导致黑屏，
**绝对不要碰**。

### 2. I/O 调度

```text
nandd / nandc / nandk / nandi  ->  noop
```

### 3. 动画

```text
window_animation_scale    = 0
transition_animation_scale = 0
animator_duration_scale   = 0
```

### 4. ADB 治本

YunOS 的 adbd 会卡在「5555 LISTEN 但握手不回」。修法必须成对：

```sh
busybox killall -9 adbd
setprop service.tmp.yunos.adb stop
sleep 2
setprop service.tmp.yunos.adb start
```

只 `kill -9` 无效，init 会 respawn 一个继承坏状态的 adbd。

> 大麦 DM1016 的「第三方 adb 抢占」结论在 K62 上**不成立**
> （K62 没有第三方 adb）。两台根因不同，修法不同。

### 5. Root shell（不依赖 ADB）

`/system/bin/rootshelld`：9.4KB 静态 ARM 程序，监听 12345。
由 init 服务 `k62shell` 管理（`class main`），开机自启，进程父级是 init
不会随 shell 退出。

源码见 [tools/rootshelld.c](../tools/rootshelld.c)。要点：

```c
signal(SIGCHLD, reap);        // 回收子进程
signal(SIGHUP, SIG_IGN);      // 不因会话断开退出
setsockopt(SO_REUSEADDR);     // 重启后能立刻 bind
accept 失败不退出，usleep 后继续
子进程 setsid() + dup2 + exec /system/bin/sh -i
```

**可执行文件放 `/system/bin/`**，不要放 `/data/local/tmp`——
YunOS 的 `yunos_permission.sh` 会对 `/data` 下可执行文件 `chmod a-x`，
导致重启后权限丢失。

### 6. Kodi 16.1 修复

**症状**：点 Kodi 后黑屏几秒 → 「应用错误」弹窗 → 退出。

**日志**：

```text
java.lang.UnsatisfiedLinkError: Couldn't load kodi from loader
  dalvik.system.PathClassLoader[DexPathList[[zip file "/system/app/Kodi.apk"],
  nativeLibraryDirectories=[/vendor/lib, /system/lib]]]: findLibrary returned null
```

**原因**：只把 `Kodi.apk` 拷进 `/system/app`，没有安装原生库。
Android 4.4 的系统应用**不会**从 APK 内部解压 `lib/armeabi-v7a/*.so`。

**关键**：`pm dump org.xbmc.kodi | grep nativeLibraryPath` 显示的是
`/data/app-lib/Kodi`，**不是** `/system/lib`。放 `/system/lib` 无效（试过，仍报错）。

**修法**：

```sh
# 1. 从 APK 解出 59 个 so（共 70MB，libkodi.so 单独 42.7MB）
unzip -j -o Kodi-16.1.apk "lib/armeabi-v7a/*.so"

# 2. 放到包管理器认的路径
mkdir -p /data/app-lib/Kodi
cp *.so /data/app-lib/Kodi/
chmod 755 /data/app-lib/Kodi
chmod 644 /data/app-lib/Kodi/*.so
```

放好后 Kodi 直接进 MainActivity。`/system/lib` 里的副本**不需要**
（验证过：删掉后 Kodi 仍正常）。

### 7. 精简

删除的预装 APK（`/system/etc/property/app/`，共 48MB）：

```text
HDP_65.apk  com.shafa.market_4.6.5.apk  tv.buding_3.2.6.apk  txsp.apk  ykpj.apk
```

删除的第三方包：

```text
com.shafa.market  hdpfans.com  com.dianlv.tv  com.youku.tv.c
```

删除的系统资源：

```text
/system/media/images/wallpapers    12MB
/system/media/images/screensaver   6.3MB
/system/media/bootanimation.zip    720KB
```

**保留**（影响日用，未动）：AirplayServer / DLNAServer / RemoteControlServer /
DeviceManager / IC / UUID / FastKey / StartActivity。

### 8. 清理

```text
/data/tombstones/*            崩溃转储
/data/system/dropbox/*        系统日志
/cache/backup/*
/mnt/sdcard/yoslog.*          YunOS 日志（每次开机几十 MB）
/mnt/sdcard/LOST.DIR/*        损坏文件残留（3.4MB）
/data/data/org.xbmc.kodi/cache/apk   Kodi 首次运行失败残留（51MB）
```

## 开机脚本

`scripts/k62_fix.sh`（服务 `k62_fix`，`sys.boot_completed=1` 触发）：
等网络 → noop 调度 → 关动画 → 重启 adbd → 确认 rootshelld → 清垃圾

`scripts/k62_perf.sh`（服务 `k62_perf`，`sys.boot_completed=1` 触发）：
等 45 秒 → 设 ondemand + 1.008GHz → 4 核上线 → 验证 → 60 秒看护
（掉核重设，连续 3 次失败回退 fantasys）

日志：`/data/local/tmp/k62_fix.log`、`/data/local/tmp/k62_perf.log`

## 踩过的坑

1. **`max_cpu_lock=2` + `hotplug_lock=2` + `max_power=1` 会黑屏**。
   写这三个会让 cpu0 掉线，只剩单核，zygote 起不来。

2. **`/data` 重挂丢掉 `nomblk_io_submit` 会让所有 Java 进程死**。
   症状：`java.io.SyncFailedException: fsync failed: EINVAL`，`pm` 被 `Killed`。
   修法：`mount -o remount,rw,barrier=1,nomblk_io_submit,data=ordered,noauto_da_alloc /data`
   （实际为 `nomblk_io_submit`）

3. **LMK `minfree` 拉高会让 `pm` 被 OOM kill**。1GB 机器不要动这个。

4. **`/data/local/tmp` 下的可执行文件重启后权限会掉**。
   所以 rootshelld 放 `/system/bin/`。

5. **busybox 1.18 的 `setsid` 不支持 `-f`**，`setsid prog &` 在 Android 4.4 上
   仍可能被 SIGHUP 带走。交给 init 管才稳。

6. **`/sdcard` 上 `screencap` 的输出需要 `chmod 644` 才能 adb pull**。

7. **`pm`/`am` 在 root shell 里跑会打印 `fsync EINVAL` 的 Java 堆栈**。
   那是 stdout 重定向到 socket 时的正常现象，不是故障。

8. **判断 CPU 性能只认 `time_in_state`**，`scaling_max_freq` 会误导。

## 固件

见 [firmware/](../firmware/README.md)，镜像本体体积大，未随仓库推送。
MD5 见 [firmware/MD5SUMS.txt](../firmware/MD5SUMS.txt)。

## 回退

```sh
# 恢复原厂 governor
echo fantasys > /sys/devices/system/cpu/cpu0/cpufreq/scaling_governor

# 停用性能服务
mount -o remount,rw /system
sed -i '/start k62_perf/d' /system/etc/init.yunos.rc
rm /system/etc/k62_perf.sh

# 停用 root shell
sed -i '/service k62shell/,+4d' /system/etc/init.yunos.rc

# 恢复原厂系统（线刷）
# D:\K62\A31s_KX_20141104.img
```

刷回基线镜像会覆盖 `/system/etc/` 下的脚本，需要重新推送。
