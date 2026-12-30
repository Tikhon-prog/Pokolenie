#!/usr/bin/env bash
# Collect Android device metadata and capture one interactive app session.
# Usage: bash tool/collect_ai_benchmark_android.sh [serial]
set -euo pipefail

PACKAGE="ru.pokolenie.navigator"
SERIAL="${1:-${ANDROID_SERIAL:-}}"
ADB=(adb)
if [ -n "$SERIAL" ]; then ADB+=( -s "$SERIAL" ); fi
OUT="${AI_BENCHMARK_OUT:-$PWD/ai-benchmark-android-$(date +%Y%m%d-%H%M%S)}"
mkdir -p "$OUT"

"${ADB[@]}" get-state >/dev/null
{
  manufacturer=$("${ADB[@]}" shell getprop ro.product.manufacturer)
  model=$("${ADB[@]}" shell getprop ro.product.model)
  android=$("${ADB[@]}" shell getprop ro.build.version.release)
  api=$("${ADB[@]}" shell getprop ro.build.version.sdk)
  echo "captured_at=$(date --iso-8601=seconds 2>/dev/null || date)"
  echo "device=$manufacturer $model"
  echo "android=$android api=$api"
  echo
  echo "=== CPU ==="
  "${ADB[@]}" shell cat /proc/cpuinfo
  echo
  echo "=== MEMORY ==="
  "${ADB[@]}" shell cat /proc/meminfo
  echo
  echo "=== SWAP ==="
  "${ADB[@]}" shell cat /proc/swaps
  echo
  echo "=== STORAGE ==="
  "${ADB[@]}" shell df -T /data || true
  echo
  echo "=== APP ==="
  "${ADB[@]}" shell dumpsys package "$PACKAGE" | grep -E 'versionName=|versionCode=' || true
} > "$OUT/host-info.txt"

"${ADB[@]}" shell am force-stop "$PACKAGE"
LOG="$OUT/app-run.log"
"${ADB[@]}" logcat -v threadtime -s flutter:D flutter:I > "$LOG" &
LOGCAT_PID=$!
cleanup() {
  kill "$LOGCAT_PID" 2>/dev/null || true
  wait "$LOGCAT_PID" 2>/dev/null || true
}
trap cleanup EXIT
"${ADB[@]}" shell monkey -p "$PACKAGE" 1 >/dev/null
echo "Приложение запущено. Выполни один запрос в локальном ИИ и дождись ответа."
read -r -p "Нажми Enter после завершения прогона..."
"${ADB[@]}" shell dumpsys meminfo "$PACKAGE" > "$OUT/app-memory.txt"
cleanup
trap - EXIT
echo "Результаты: $OUT"
