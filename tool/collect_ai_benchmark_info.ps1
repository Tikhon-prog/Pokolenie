# Collect Windows host metadata for the local AI benchmark.
# Run from the repository root:
#   powershell -ExecutionPolicy Bypass -File .\tool\collect_ai_benchmark_info.ps1
$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $PSScriptRoot
$Stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$Out = if ($env:AI_BENCHMARK_OUT) { $env:AI_BENCHMARK_OUT } else { Join-Path $Root "ai-benchmark-$Stamp" }
New-Item -ItemType Directory -Force -Path $Out | Out-Null
$Info = Join-Path $Out 'host-info.txt'
$Lines = @()
$Lines += "captured_at=$(Get-Date -Format o)"
try { $Lines += "commit=$(& git -C $Root rev-parse HEAD)" } catch { $Lines += 'commit=unknown' }
try { $Lines += "branch=$(& git -C $Root branch --show-current)" } catch { $Lines += 'branch=unknown' }
$Lines += ''
$Lines += '=== OS ==='
$Lines += (Get-CimInstance Win32_OperatingSystem | Format-List Caption,Version,BuildNumber,OSArchitecture | Out-String)
$Lines += '=== CPU ==='
$Lines += (Get-CimInstance Win32_Processor | Format-List Name,NumberOfCores,NumberOfLogicalProcessors,MaxClockSpeed | Out-String)
$Lines += '=== MEMORY ==='
$Lines += (Get-CimInstance Win32_ComputerSystem | Format-List TotalPhysicalMemory | Out-String)
$Lines += (Get-CimInstance Win32_OperatingSystem | Format-List FreePhysicalMemory,TotalVisibleMemorySize | Out-String)
$Lines += '=== STORAGE ==='
$Lines += (Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$($env:SystemDrive)'" | Format-List DeviceID,FileSystem,Size,FreeSpace | Out-String)
$Lines += '=== TOOLCHAIN ==='
try { $Lines += (& flutter --version 2>&1 | Out-String) } catch { $Lines += 'flutter=not_found' }
try { $Lines += (& dart --version 2>&1 | Out-String) } catch { $Lines += 'dart=not_found' }
$Lines | Set-Content -Encoding UTF8 $Info
Write-Host "Метаданные сохранены: $Info"
Write-Host 'Для каждого прогона сохрани логи ai_timing из консоли приложения.'
