#!/system/bin/sh
# K62 performance: ondemand + 1.008GHz.
# Proven by load test: fantasys throttles to 720MHz and drops to 2 cores;
# ondemand holds 1.008GHz on all 4 cores for 40s+ under full load.
# Vendor re-applies fantasys during boot, so re-apply after boot settles,
# then keep checking. If cores drop, revert to fantasys (safe fallback).
LOG=/data/local/tmp/k62_perf.log
exec >>$LOG 2>&1
BB=/system/bin/busybox
echo "=== perf start $(date)"

P0=/sys/devices/system/cpu/cpu0/cpufreq
[ -d "$P0" ] || { echo "no cpufreq"; exit 0; }

# wait for boot to settle
sleep 45

apply() {
  for c in 0 3; do
    P=/sys/devices/system/cpu/cpu$c/cpufreq
    [ -d "$P" ] || continue
    $BB echo ondemand > $P/scaling_governor 2>/dev/null
    $BB echo 1008000 > $P/scaling_max_freq 2>/dev/null
    $BB echo 1008000 > $P/scaling_min_freq 2>/dev/null
  done
  for c in 1 2 3; do
    $BB echo 1 > /sys/devices/system/cpu/cpu$c/online 2>/dev/null
  done
}

apply
sleep 15

# verify; retry up to 6 times if the vendor overwrote us
n=0
while [ $n -lt 6 ]; do
  G=$($BB cat $P0/scaling_governor 2>/dev/null)
  ON=$($BB cat /sys/devices/system/cpu/online 2>/dev/null)
  echo "check$n gov=$G online=$ON cur=$($BB cat $P0/scaling_cur_freq 2>/dev/null)"
  [ "$G" = "ondemand" ] && break
  n=$((n+1)); sleep 15; apply
done

# watchdog: keep 4 cores online; revert only if something goes badly wrong
bad=0
while [ $bad -lt 3 ]; do
  sleep 60
  ON=$($BB cat /sys/devices/system/cpu/online 2>/dev/null)
  case "$ON" in
    0-3) bad=0 ;;
    *)   apply; bad=$((bad+1)); echo "cores=$ON reapplied (bad=$bad)" ;;
  esac
done
echo "watchdog gave up, reverting to vendor governor"
$BB echo fantasys > $P0/scaling_governor 2>/dev/null
