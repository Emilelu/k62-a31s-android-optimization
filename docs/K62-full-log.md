# 嘉视丽 K62 完整折腾记录

从拿到盒子到优化完成，按时间顺序记录。包含每一步的依据、结果，以及踩的每个坑。

## 设备

```text
型号:      嘉视丽 K62
SoC:       Allwinner A31s (sun6i), 4x Cortex-A7 @ 1.008GHz
RAM:       1GB DDR3（内核可见 843MB）
NAND:      8GB SpecTek/Micron PFB29-12AR TSOP48
WiFi:      RTL8189ES
主板:      LY313-v3.1
分区:      system 756MB / data 1009MB / cache 504MB / databk 125MB / sdcard 4.2GB
```

盒子**没有 TF 卡槽，没有复位孔**。进入 FEL 只能通过待机键，这是后续所有操作的前提。

## 时间线

### 1. 官方系统恢复与 FEL 打通

最初的诉求是连上盒子拿到 root 刷系统。盒子出厂是 YunOS 4.2.2（`1.7.4-R-20141104.0110`），
型号 `PULIER_A31S_KX`。

FEL 进入方式（这个踩了很久才试对）：

```text
待机键状态：蓝灯 → 按一下（变红）→ 长按约 5 秒（变蓝）→ 插 A-A 线
```

用 PhoenixSuit V1.09 刷官方 `A31s_KX_20141104.img` 成功，ADB over TCP 5555 可用。

驱动：`VID_1F3A&PID_EFE8`，对应 `AW_Driver\usbdrv.inf`。
用 `pnputil /add-driver` 以管理员身份安装，设备状态变为 `OK`。

### 2. 换 4.4.2 系统

想要更干净的系统，选了 QLZY 的 Android 4.4.2 包。用 imagewty-tool 解包、
改 system、repack 成 `IMAGEWTY` 格式，PhoenixSuit 线刷成功。

这一版是 `K62_CLEAN.img`（429MB，MD5 `0a29441202bb8f0cd6184928d87d853e`）。

踩坑：`E: footer is wrong` / `signature verification failed`。
这是整文件签名校验和 recovery 密钥的问题，放弃 U 盘 OTA 路线，全部走线刷。

### 3. ADB 反复 offline

4.4.2 刷完后 ADB 反复掉线。现象：

```text
adb connect → failed to connect
adb devices → offline
```

排查过程：

- `busybox netstat -tln` 显示 5555 `LISTEN`，但有一条 ESTABLISHED 连接的 **Recv-Q = 310**
- 这个 Recv-Q 就是我们发的 CNXN 包，躺在内核接收队列里**没被读走**
- 结论：TCP 握手成功、数据到达，但 adbd 从来没有 `read()` 这个 socket

**这个证据推翻了两个早期假设**：

- 不是「内核特性不兼容」（换回原厂 boot 后依然 silent）
- 不是「property area futex 死锁」（`wchan` 显示 `poll_schedule_timeout`，不是 `futex_wait`）

真正的修法（YunOS 特有）：

```sh
busybox killall -9 adbd
setprop service.tmp.yunos.adb stop
sleep 2
setprop service.tmp.yunos.adb start
```

**只 `kill -9` 无效**：init 会立刻 respawn 一个**继承坏状态**的 adbd（观察到
PID 27462 → 2707 → 3604 → 4300，全都无效）。必须先 `stop` 让 init 把
service 状态清掉，再 `start` 才是全新实例。

固化到开机脚本后，重启后自动 `device`，不需要人工干预。

### 4. 激活弹窗

每次开机弹「激活失败 原因19-设备型号不存在」。

原因：我把 `ro.product.model` 改成了 `K62_CLEAN`，YunOS 激活服务按型号白名单校验，
不认识这个型号。

改回原值后消失：

```text
ro.product.model=INPHIC_I9E
ro.build.display.id=KOT49H.20160112 QLZY test-keys
```

**注意**：`ro.build.display.id` 和型号都不能改，两个都改会触发激活失败。

### 5. rootshell 替代 ADB

ADB 不稳定，做了一个 TCP root shell 兜底，端口 12345。

**第一版踩的坑**：用 `&` 起在脚本里，进程随父 shell 退出而死。
换 `setsid` 也不行——**busybox 1.18 的 `setsid` 不支持 `-f`**，而且
`setsid prog &` 在 Android 4.4 上仍可能被 SIGHUP 带走。

**正确做法**：写成 init 服务，父进程是 init，不会随 shell 退出。

```text
service k62shell /system/bin/rootshelld
    class main
    user root
    group root
    oneshot
```

**重写时补的几项**（第一版缺这些导致「端口开着但 accept 卡住」）：

```c
signal(SIGCHLD, reap);        // 回收子进程，避免僵尸
signal(SIGHUP, SIG_IGN);      // 不因会话断开退出
setsockopt(SO_REUSEADDR);     // 重启后能立刻 bind
accept 失败不退出，usleep 后继续
子进程里 setsid() + dup2 + exec /system/bin/sh -i
```

**可执行文件必须放 `/system/bin/`**：`/data/local/tmp` 下的可执行文件重启后
权限会掉（YunOS 的 `yunos_permission.sh` 会对 `/data` 下所有可执行文件
`chmod a-x`）。用户明确反馈过「每次都要手动 chmod 755」。

### 6. 性能调优——最大的坑

先测，不要猜。判断依据是 `time_in_state`：

```sh
busybox cat /sys/devices/system/cpu/cpu0/cpufreq/stats/time_in_state
```

逐行输出「频率 累计10ms次数」，只有次数 > 0 的频率才是实际用过的。

**不要用 `scaling_max_freq` 判断**——它是误导性的。

#### 实测：原厂 governor 不会满载

| governor | 空闲 | 满载 30 秒 |
|---|---|---|
| fantasys（原厂） | 360MHz / 2核 | **720MHz 封顶，20 秒后掉回 2 核** |
| ondemand + min=max=1.008GHz | 1008000MHz / 4核 | **1008000MHz / 4核，40 秒无退化** |

判定数据：用 fantasys 满载 30 秒后，`1008000` 行的计数**没有增长**（2215→2215），
`720000` 行涨了 1838。切 ondemand 后 `1008000` 行持续增长。

所以换 ondemand 是**实打实的收益**，不是理论推断。

#### 三次危险操作导致黑屏

1. **写 Allwinner 私有锁**

```sh
echo 2 > /sys/devices/system/cpu/cpufreq/fantasys/max_cpu_lock
echo 2 > /sys/devices/system/cpu/cpufreq/fantasys/hotplug_lock
echo 1 > /sys/devices/system/cpu/cpufreq/fantasys/max_power
```

写后 cpu0 掉线，`online` 变成 `0,2` 甚至只剩单核。**绝对不要碰这三项。**

2. **拉高 LMK minfree**

```sh
echo 4096,8192,12288,16384,20480,24576 > /sys/module/lowmemorykiller/parameters/minfree
```

1GB 机器上这个值会让 `pm` 被 OOM kill（输出 `Killed`，退出码 137）。**不要动 LMK。**

3. **重新挂载 /data 丢掉选项**

```sh
mount -o remount,rw /data      # 丢掉了 nomblk_io_submit
```

症状非常有辨识度：

```text
java.io.SyncFailedException: fsync failed: EINVAL (Invalid argument)
```

所有 Java 进程当场死亡，zygote 起不来，黑屏。

**唯一修法**：

```sh
mount -o remount,rw,barrier=1,nomblk_io_submit,data=ordered,noauto_da_alloc /data
setprop ctl.restart zygote
```

黑屏后盒子的 root shell 会半死（端口开着但不回显），只能**拔电源重启**，
重启瞬间抢进去执行修复命令。我写了个循环脚本，在开机后的窗口期自动打进修复指令。

#### 固化性能配置

原厂 governor 会在开机时重新写入，所以必须在 init 服务里做，并加看护：

```text
service k62_perf /system/bin/sh /system/etc/k62_perf.sh
    class late_start
    user root
    oneshot

on property:sys.boot_completed=1
    start k62_perf
```

脚本逻辑：

1. `sleep 45` 等系统真正稳定（启动早期写会被覆盖）
2. 写 ondemand + max/min，`sleep 15` 后读回验证
3. 被改回就重写，最多重试 6 次
4. 60 秒看护：检测 4 核是否掉线，掉线就重写
5. 连续 3 次失败则**回退 fantasys**（安全兜底，不会死循环）

### 7. 与大麦 DM1016 的对齐

大麦 agent 那边做了一次决定性实验：杀掉 `com.shafa.market.remote` 拉起的
第三方 `adb`（u0_a56）后，DM1016 的 ADB 立刻从 offline 变 device。

**结论在 K62 上不成立**：我查了 K62 的完整进程列表，**没有任何第三方 adb**，
`com.shafa.market` 已卸载。K62 的根因是 YunOS 自身 adbd 状态坏。

两台的修法因此不同：

| | K62 (YunOS) | DM1016 |
|---|---|---|
| 根因 | adbd 自身状态坏，init respawn 继承坏状态 | 沙发管家第三方 adb 抢占 5555 |
| 修法 | `killall -9` + `service.tmp.yunos.adb stop/start` | 杀/禁用 `com.shafa.market.remote` |

但排查顺序是对的，**已采纳**：ADB offline 先看 `ps` 全量找第三方 adb。

### 8. Kodi 16.1 修复

症状：点 Kodi 后黑屏几秒 → 「应用错误」弹窗 → 退出。

日志：

```text
java.lang.UnsatisfiedLinkError: Couldn't load kodi from loader
  dalvik.system.PathClassLoader[DexPathList[[zip file "/system/app/Kodi.apk"],
  nativeLibraryDirectories=[/vendor/lib, /system/lib]]]: findLibrary returned null
```

**原因**：当初只把 `Kodi.apk` 拷进 `/system/app`，没有安装原生库。
Android 4.4 的系统应用**不会**从 APK 内部解压 `lib/armeabi-v7a/*.so`。

**关键点**：`pm dump org.xbmc.kodi | grep nativeLibraryPath` 显示的是
`/data/app-lib/Kodi`，**不是** `/system/lib`。

我先放 `/system/lib`，**依然报错**；换成 `/data/app-lib/Kodi` 才启动成功。

```sh
unzip -j -o Kodi-16.1.apk "lib/armeabi-v7a/*.so"   # 59 个 so，共 70MB
mkdir -p /data/app-lib/Kodi
cp *.so /data/app-lib/Kodi/
chmod 755 /data/app-lib/Kodi
chmod 644 /data/app-lib/Kodi/*.so
```

`/system/lib` 里的副本**不需要**（验证过：删掉后 Kodi 仍正常），已回收 70MB。

### 9. 存储清理

安全、无副作用的清理项：

```sh
rm -f /mnt/sdcard/yoslog.*          # YunOS 每次开机写几十 MB 日志
rm -rf /data/tombstones/*           # 崩溃转储
rm -f /data/system/dropbox/*        # 系统日志
rm -rf /cache/backup/*              # 备份分区
rm -rf /mnt/sdcard/LOST.DIR/*       # 损坏文件残留（3.4MB）
rm -rf /data/data/org.xbmc.kodi/cache/apk   # Kodi 首次运行失败残留（51MB）
```

### 10. 精简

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

### 11. 清理预装恢复逻辑

`/system/bin/yunos_property_app_recovery.sh` 会在首次开机时把
`/system/etc/property/app/*.apk` 全部重新 `pm install` 回来。

已删除该目录下的 APK，并 `touch /data/system.notfirstrun` 让脚本跳过，
避免下次开机又装回去。

## 最终状态

```text
型号:     INPHIC_I9E
版本:     KOT49H.20160112 QLZY test-keys
CPU:      ondemand @ 1008000, 4 核全在线
IO:       noop
动画:     全 0
内存:     418MB 可用 / 843MB
应用:     29 个，无 disabled
system:   377MB 已用 / 757MB（50%）
data:     208MB 已用 / 1009MB（21%）
sdcard:   4.9MB 已用 / 4.2GB（0%）
ADB:      192.168.31.97:5555 → device（重启自动恢复）
Root:     192.168.31.97:12345（不依赖 ADB，重启自启）
崩溃:     0 tombstone
```

重启验证过，所有配置自动恢复，无需人工干预。

## 踩坑速查

| 坑 | 症状 | 修法 |
|---|---|---|
| `max_cpu_lock` / `hotplug_lock` / `max_power` | cpu0 掉线，黑屏 | 写 0 恢复；**以后不要写** |
| LMK minfree 拉高 | `pm` 被 Killed 137 | 恢复原厂 `2048,4096,6144,8192,10240,12288` |
| `/data` 重挂丢 `nomblk_io_submit` | `fsync EINVAL`，Java 全死 | 完整选项重挂 + 重启 zygote |
| 只 `kill -9 adbd` | adbd 又卡死 | 必须再走 `service.tmp.yunos.adb stop/start` |
| `ro.product.model` 改掉 | 激活失败 原因19 | 改回 `INPHIC_I9E` |
| Kodi 只拷 APK | `UnsatisfiedLinkError` | 库放 `/data/app-lib/Kodi` |
| rootshell 用 `&` 起 | 进程随 shell 退出 | 交给 init 服务 |
| `setsid` 无 `-f` | 仍可能被 SIGHUP 带走 | 同上 |
| `/data/local/tmp` 可执行文件 | 重启后权限掉 | 放 `/system/bin/` |
| 用 `scaling_max_freq` 判断性能 | 被误导以为已满频 | **只看 `time_in_state`** |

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

注意：刷回基线镜像会覆盖 `/system/etc/` 下的脚本，需要重新推送。
