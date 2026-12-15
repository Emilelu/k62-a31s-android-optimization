#!/system/bin/sh
# K62_CLEAN boot fix v12 - MINIMAL & SAFE
# Only proven-safe actions. Never fights the fantasys governor, never touches
# zram / LMK / vm tunables / cpu freq locks - those caused a black screen before.
LOG=/data/local/tmp/k62_fix.log
exec >>$LOG 2>&1
echo "=== k62_fix v12 start $(date)"
BB=/system/bin/busybox

# 1) wait for network (max ~120s)
i=0
while [ $i -lt 60 ]; do
  IP=$($BB ifconfig 2>/dev/null | $BB grep -o 'inet addr:[0-9.]*' | $BB grep -v 127.0.0.1)
  [ -n "$IP" ] && break
  sleep 2
  i=$((i+1))
done
echo "network: $IP"

# 2) io scheduler = noop on NAND (proven, harmless)
for b in nandd nandc nandk nandi; do
  $BB echo noop > /sys/block/$b/queue/scheduler 2>/dev/null
done
echo "sched: $($BB cat /sys/block/nandd/queue/scheduler 2>/dev/null)"

# 3) animations off (proven, harmless)
settings put global window_animation_scale 0
settings put global transition_animation_scale 0
settings put global animator_duration_scale 0

# 4) restart adbd - THE fix for YunOS adbd going offline
setprop service.adb.tcp.port 5555
$BB killall -9 adbd 2>/dev/null
sleep 2
setprop service.tmp.yunos.adb stop
sleep 2
setprop service.tmp.yunos.adb start
sleep 3
echo "adbd:"
$BB ps | $BB grep adbd
$BB netstat -tln | $BB grep 5555

# 5) root shell daemon (init service k62shell)
if ! $BB ps | $BB grep -q rootshelld; then
  setprop ctl.start k62shell 2>/dev/null
  sleep 2
fi
echo "rootshell:"
$BB ps | $BB grep rootshelld | $BB grep -v grep
$BB netstat -tln | $BB grep 12345

# 6) junk cleanup (proven, harmless)
$BB rm -f /mnt/sdcard/yoslog.* 2>/dev/null
$BB rm -rf /data/tombstones/* 2>/dev/null
$BB rm -f /data/system/dropbox/* 2>/dev/null

echo "=== k62_fix v12 done $(date)"
exit 0
