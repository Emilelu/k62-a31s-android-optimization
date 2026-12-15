# 嘉视丽 K62 (Allwinner A31s) 安卓盒子优化

Android 4.4.2 盒子的完整优化记录：性能调优、ADB 修复、root shell、Kodi 修复、
系统精简与存储清理。

## 目录

```text
docs/K62-optimization-README.md    优化总览（硬件、状态、各项优化、踩坑）
docs/K62-full-log.md               从头到尾的完整时间线（含每步依据与结果）
docs/flash-guide.md                线刷恢复步骤 + FEL 进入方式
scripts/k62_fix.sh                开机基础优化（网络等待、noop、动画、adbd、清理）
scripts/k62_perf.sh               CPU 性能锁定（ondemand + 1.008GHz + 看护回退）
scripts/rootshelld.bin             编译好的 root shell 守护进程（ARM 静态，9.4KB）
tools/rootshelld.c                 同上源码，含每处细节的注释
firmware/README.md                 固件清单与刷写说明
firmware/MD5SUMS.txt               固件 MD5（镜像本体未随仓库推送）
```

## 一句话结论

原厂 `fantasys` governor 在负载下**只跑到 720MHz 且掉到 2 核**，
换成 `ondemand` + `min=max=1.008GHz` 后**稳定 1.008GHz 四核全开**。
判断依据只有 `time_in_state`，不要看 `scaling_max_freq`（会误导）。

## 当前状态

```text
CPU:      ondemand @ 1008000, 4 核全在线
IO:       noop
动画:     全 0
内存:     418MB 可用 / 843MB
应用:     29 个
ADB:      重启后自动 device
Root:     12345 端口常驻，不依赖 ADB
崩溃:     0 tombstone
```

## 快速开始

刷机（PhoenixSuit 线刷，镜像见 `firmware/README.md`）：

1. 管理员运行 `启动PhoenixSuit并载入K62_CLEAN.cmd`
2. 待机键进 FEL：蓝灯 → 按一下变红 → 长按 5 秒变蓝 → 插 A-A 线

刷完后推送优化脚本：

```sh
adb connect 192.168.31.97:5555
adb push scripts/k62_fix.sh /data/local/tmp/
adb push scripts/k62_perf.sh /data/local/tmp/
adb shell su -c '
  mount -o remount,rw /system
  cp /data/local/tmp/k62_fix.sh /system/etc/k62_fix.sh
  cp /data/local/tmp/k62_perf.sh /system/etc/k62_perf.sh
  chmod 755 /system/etc/k62_fix.sh /system/etc/k62_perf.sh
  sync
'
```

并注册 init 服务（`/system/etc/init.yunos.rc` 末尾追加）：

```text
service k62_fix /system/bin/sh /system/etc/k62_fix.sh
    class late_start
    user root
    oneshot

service k62_perf /system/bin/sh /system/etc/k62_perf.sh
    class late_start
    user root
    oneshot

service k62shell /system/bin/rootshelld
    class main
    user root
    group root
    oneshot

on property:sys.boot_completed=1
    start k62_fix
    start k62_perf
```

安装 root shell（可选，不装就只能靠 ADB）：

```sh
adb push scripts/rootshelld.bin /data/local/tmp/rootshelld
adb shell su -c '
  mount -o remount,rw /system
  cp /data/local/tmp/rootshelld /system/bin/rootshelld
  chmod 755 /system/bin/rootshelld
  sync
'
```

然后上面 init 片段里的 `service k62shell` 才会生效。
之后用任意 TCP 客户端连 `192.168.31.97:12345` 直接拿 root shell
（不是 telnet 协议，是裸 TCP 转发到 `/system/bin/sh -i`）。

从源码重新编译（需要 zig 或 arm-linux-gnueabi-gcc）：

```sh
zig cc -target arm-linux-musleabi -static -Os -s tools/rootshelld.c -o rootshelld
# 产物约 9.4KB，静态链接，不依赖 Android 的 libc
```

> `scripts/rootshelld.bin` 已按 `tools/rootshelld.c` 编译好，MD5
> `3c4a2a7ce2eb72cc5e16a0e95a688704`，可直接用。

细节与回退见 [docs/K62-optimization-README.md](docs/K62-optimization-README.md)。

## 本地归档位置

本仓库在 D 盘的归档副本：`D:\K62\repo\`（含 git 历史）

固件镜像不在此仓库内，放在 `D:\K62\firmware\`；刷机工具在 `D:\K62\tools\`；
PhoenixSuit 在 `D:\K62\PhoenixSuit\`。详见 [firmware/README.md](firmware/README.md)。
