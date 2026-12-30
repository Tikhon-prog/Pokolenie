#!/usr/bin/env bash
# Collect reproducible host metadata and optionally capture one app run.
# Usage:
#   bash tool/collect_ai_benchmark_info.sh
#   bash tool/collect_ai_benchmark_info.sh -- ./build/linux/x64/release/bundle/pokolenie
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="${AI_BENCHMARK_OUT:-$ROOT/ai-benchmark-$(date +%Y%m%d-%H%M%S)}"
mkdir -p "$OUT"
INFO="$OUT/host-info.txt"

{
  echo "captured_at=$(date --iso-8601=seconds 2>/dev/null || date)"
  echo "commit=$(git -C "$ROOT" rev-parse HEAD 2>/dev/null || echo unknown)"
  echo "branch=$(git -C "$ROOT" branch --show-current 2>/dev/null || echo unknown)"
  echo
  echo "=== OS ==="
  uname -a
  if [ -r /etc/os-release ]; then cat /etc/os-release; fi
  echo
  echo "=== CPU ==="
  if command -v lscpu >/dev/null 2>&1; then lscpu; else head -n 30 /proc/cpuinfo; fi
  echo
  echo "=== MEMORY ==="
  if command -v free >/dev/null 2>&1; then free -b; fi
  if [ -r /proc/meminfo ]; then
    grep -E '^(MemTotal|MemAvailable|SwapTotal|SwapFree):' /proc/meminfo
  fi
  echo
  echo "=== SWAP ==="
  if command -v swapon >/dev/null 2>&1; then swapon --show --bytes; fi
  echo
  echo "=== STORAGE ==="
  df -T "$HOME"
  if command -v lsblk >/dev/null 2>&1; then
    lsblk -o NAME,TYPE,SIZE,ROTA,TRAN,MOUNTPOINT
  fi
  echo
  echo "=== TOOLCHAIN ==="
  if command -v flutter >/dev/null 2>&1; then flutter --version; fi
  if command -v dart >/dev/null 2>&1; then dart --version 2>&1; fi
  grep -E '^(version|environment):' "$ROOT/pubspec.yaml" || true
} > "$INFO"

echo "Метаданные сохранены: $INFO"
if [ "$#" -gt 0 ]; then
  if [ "$1" = "--" ]; then shift; fi
  if [ "$#" -eq 0 ]; then
    echo "После -- укажи команду запуска приложения." >&2
    exit 2
  fi
  LOG="$OUT/app-run.log"
  echo "Лог запуска: $LOG"
  if [ -x /usr/bin/time ]; then
    /usr/bin/time -v "$@" 2>&1 | tee "$LOG"
  else
    "$@" 2>&1 | tee "$LOG"
  fi
else
  echo "Для записи запуска добавь -- и команду приложения."
fi
