# 《无畏契约》全自动 Wi-Fi 防跳 Ping 后台守护脚本
# 逻辑：
# 1. 开机/启动时确保 Wi-Fi 自动配置为开启（不影响开机/睡眠重连 Wi-Fi）
# 2. 检测到目标游戏运行时，自动关闭 Windows WLAN 周期性后台扫热点
# 3. 退出游戏或检测到 Wi-Fi 断开时，立刻自动恢复 Wi-Fi 自动配置

$ErrorActionPreference = "SilentlyContinue"
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$rootDir = Split-Path -Parent $scriptDir
$configPath = Join-Path $rootDir "config.json"
$logFile = Join-Path $scriptDir "auto_guard.log"

# 默认配置（若 config.json 存在则覆盖）
$targetProcesses = @("VALORANT-Win64-Shipping", "VALORANT")
$pollInterval = 5
$maxLogLines = 50
if (Test-Path -LiteralPath $configPath) {
    try {
        $cfg = Get-Content -LiteralPath $configPath -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($cfg.targetProcesses -and $cfg.targetProcesses.Count -gt 0) {
            $targetProcesses = @($cfg.targetProcesses)
        }
        if ($cfg.pollIntervalSeconds -and [int]$cfg.pollIntervalSeconds -ge 2) {
            $pollInterval = [int]$cfg.pollIntervalSeconds
        }
        if ($cfg.maxLogLines -and [int]$cfg.maxLogLines -ge 10) {
            $maxLogLines = [int]$cfg.maxLogLines
        }
    } catch {}
}

# 单实例互斥锁，防止重复运行
$createdNew = $false
$mutex = New-Object System.Threading.Mutex($true, "Global\ValorantWiFiAutoGuardMutex", [ref]$createdNew)
if (-not $createdNew) {
    exit 0
}

function Get-PrimaryWlanAdapter {
    $adapters = Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object {
        ($_.PhysicalMediaType -eq "Native 802.11" -or $_.MediaType -eq "Native 802.11" -or $_.Name -match "^(WLAN|Wi-Fi)") -and
        $_.InterfaceDescription -notmatch "Virtual|Wi-Fi Direct|TAP|TUN|Mihomo|Clash|Meta|Hyper-V|VMware"
    }
    if (-not $adapters) { return $null }
    $up = $adapters | Where-Object { $_.Status -eq "Up" } | Select-Object -First 1
    if ($up) { return $up }
    return ($adapters | Select-Object -First 1)
}

function Write-Log {
    param([string]$Msg)
    $ts = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    Add-Content -Path $logFile -Value "[$ts] $Msg" -Encoding UTF8
    $lines = Get-Content -Path $logFile -Encoding UTF8 -ErrorAction SilentlyContinue
    if ($lines -and $lines.Count -gt $maxLogLines) {
        $lines | Select-Object -Last $maxLogLines | Set-Content -Path $logFile -Encoding UTF8
    }
}

function Set-AutoConfig {
    param(
        [bool]$Enable,
        [string]$InterfaceName
    )
    if (-not $InterfaceName) { return }
    $val = if ($Enable) { "yes" } else { "no" }
    & netsh.exe wlan set autoconfig enabled=$val interface="$InterfaceName" | Out-Null
}

$activeIfaceName = $null

try {
    $initWlan = Get-PrimaryWlanAdapter
    if ($initWlan) {
        $activeIfaceName = $initWlan.Name
        # 若驱动支持 MIMO 节能属性，自动设置为无 SMPS (3)
        $mimo = Get-NetAdapterAdvancedProperty -Name $activeIfaceName -RegistryKeyword "MIMOPowerSaveMode" -ErrorAction SilentlyContinue
        if ($mimo -and $mimo.RegistryValue -ne "3") {
            Set-NetAdapterAdvancedProperty -Name $activeIfaceName -RegistryKeyword "MIMOPowerSaveMode" -RegistryValue 3 -ErrorAction SilentlyContinue
            Write-Log "已将网卡 [$activeIfaceName] 的 MIMO 节能模式调整为无 SMPS (3)"
        }
        # 启动时先恢复 autoconfig=yes，确保睡眠唤醒或重启后正常自动连网
        Set-AutoConfig -Enable $true -InterfaceName $activeIfaceName
    }

    $inGameMode = $false
    Write-Log ("全自动守护已启动（网卡: {0}，监听进程: {1}）。" -f $(if($activeIfaceName){$activeIfaceName}else{"未检测到"}), ($targetProcesses -join ", "))

    while ($true) {
        $gameProc = Get-Process -Name $targetProcesses -ErrorAction SilentlyContinue
        $wlan = Get-PrimaryWlanAdapter
        if ($wlan) { $activeIfaceName = $wlan.Name }
        $wlanUp = ($wlan -and $wlan.Status -eq "Up")

        if ($gameProc -and $wlanUp) {
            if (-not $inGameMode) {
                Set-AutoConfig -Enable $false -InterfaceName $activeIfaceName
                $inGameMode = $true
                Write-Log "检测到游戏启动 -> 自动关闭 [$activeIfaceName] 后台扫描（防跳 Ping 生效）"
            }
        } else {
            if ($inGameMode) {
                Set-AutoConfig -Enable $true -InterfaceName $activeIfaceName
                $inGameMode = $false
                $reason = if (-not $gameProc) { "游戏已退出" } else { "检测到 Wi-Fi 断开" }
                Write-Log "$reason -> 自动恢复 [$activeIfaceName] 日常模式（保障自动重连与搜网）"
            }
        }

        Start-Sleep -Seconds $pollInterval
    }
} finally {
    if ($activeIfaceName) {
        Set-AutoConfig -Enable $true -InterfaceName $activeIfaceName
    }
    $mutex.ReleaseMutex() | Out-Null
    $mutex.Dispose()
}