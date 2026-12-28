# 打瓦 Wi-Fi 防跳 Ping 专项优化工具（兼容 Windows 10/11 主流无线网卡）
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$Host.UI.RawUI.WindowTitle = "打瓦 Wi-Fi 防跳 Ping 优化工具"

# 确保以管理员权限运行
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Host "正在请求管理员权限..." -ForegroundColor Yellow
    Start-Process powershell.exe -Verb RunAs -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`""
    exit
}

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$rootDir   = Split-Path -Parent $scriptDir
$configPath = Join-Path $rootDir "config.json"
$taskName  = "Valorant_WiFi_AutoGuard"
$vbsPath   = Join-Path $scriptDir "run_auto_guard.vbs"

$pingSeconds = 60
$spikeThreshold = 15
if (Test-Path -LiteralPath $configPath) {
    try {
        $cfg = Get-Content -LiteralPath $configPath -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($cfg.pingTestSeconds -and [int]$cfg.pingTestSeconds -ge 5) { $pingSeconds = [int]$cfg.pingTestSeconds }
        if ($cfg.spikeThresholdMs -and [int]$cfg.spikeThresholdMs -ge 5) { $spikeThreshold = [int]$cfg.spikeThresholdMs }
    } catch {}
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

function Set-NicPropertyIfSupported {
    param(
        [string]$AdapterName,
        [string]$Keyword,
        [string]$Value
    )
    $existing = Get-NetAdapterAdvancedProperty -Name $AdapterName -RegistryKeyword $Keyword -ErrorAction SilentlyContinue
    if ($existing) {
        Set-NetAdapterAdvancedProperty -Name $AdapterName -RegistryKeyword $Keyword -RegistryValue $Value -ErrorAction SilentlyContinue
        return $true
    }
    return $false
}

function Apply-LowJitterParams {
    param([string]$AdapterName)
    $applied = @()
    if (Set-NicPropertyIfSupported $AdapterName "RoamAggressiveness" "0")        { $applied += "漫游主动性=最低" }
    if (Set-NicPropertyIfSupported $AdapterName "MIMOPowerSaveMode" "3")         { $applied += "MIMO节能=无SMPS" }
    if (Set-NicPropertyIfSupported $AdapterName "ThroughputBoosterEnabled" "0")  { $applied += "吞吐量助推器=关闭" }
    if (Set-NicPropertyIfSupported $AdapterName "CtsToItself" "1")               { $applied += "CTS-to-self=启用" }
    Disable-NetAdapterPowerManagement -Name $AdapterName -ErrorAction SilentlyContinue
    return $applied
}

function Show-Status {
    Clear-Host
    Write-Host "=========================================================" -ForegroundColor Cyan
    Write-Host "         打瓦 Wi-Fi 防跳 Ping 优化工具 (Windows)" -ForegroundColor Cyan
    Write-Host "=========================================================" -ForegroundColor Cyan

    $wlan = Get-PrimaryWlanAdapter
    if ($wlan) {
        Write-Host (" 当前无线网卡 : [{0}] {1} ({2}, {3})" -f $wlan.Name, $wlan.InterfaceDescription, $wlan.Status, $wlan.LinkSpeed)
        $props = Get-NetAdapterAdvancedProperty -Name $wlan.Name -ErrorAction SilentlyContinue |
            Where-Object { $_.RegistryKeyword -in 'RoamAggressiveness','MIMOPowerSaveMode','ThroughputBoosterEnabled','CtsToItself' }
        foreach ($p in $props) {
            Write-Host ("   - {0,-16}: {1}" -f $p.DisplayName, $p.DisplayValue) -ForegroundColor Gray
        }
    } else {
        Write-Host " [提示] 未检测到可用的 Wi-Fi 无线网卡，请确认无线网卡已启用。" -ForegroundColor Red
    }

    $task = Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue
    if ($task) {
        Write-Host " [自动守护] 已安装开机自启（进游戏自动防跳Ping，退出自动恢复）" -ForegroundColor Green
    } else {
        Write-Host " [自动守护] 未安装（推荐输入 6 安装，装完以后无需手动开关）" -ForegroundColor Yellow
    }

    $tun = Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.Name -match 'Mihomo|Clash|Meta|SingBox|Wintun' -and $_.Status -eq 'Up' }
    if ($tun) {
        Write-Host " [提醒] 检测到活跃的代理 TUN 虚拟网卡，游戏前建议关闭 TUN 模式以防抖动。" -ForegroundColor Red
    } else {
        Write-Host " [正常] 未检测到活跃的代理 TUN 虚拟网卡。" -ForegroundColor Green
    }

    Write-Host "=========================================================" -ForegroundColor Cyan
    Write-Host " [6] ★ 一键安装「全自动守护」（推荐！开游戏自动生效，退出自动恢复）" -ForegroundColor Green
    Write-Host " [7]   卸载「全自动守护」"
    Write-Host "---------------------------------------------------------" -ForegroundColor DarkGray
    Write-Host " [1] 一次性永久优化 Wi-Fi 网卡为「低抖动电竞参数」"
    Write-Host " [2] 手动开启「游戏模式」（禁止后台周期性扫 Wi-Fi）"
    Write-Host " [3] 手动恢复「日常模式」（重新允许扫描和自动连 Wi-Fi）"
    Write-Host (" [4] 实测 {0} 秒路由器网关延迟，抓取隐藏跳峰（>={1}ms 标红）" -f $pingSeconds, $spikeThreshold)
    Write-Host " [5] 恢复 Wi-Fi 网卡默认参数与日常扫描模式"
    Write-Host " [0] 退出"
    Write-Host "=========================================================" -ForegroundColor Cyan
}

while ($true) {
    Show-Status
    $choice = (Read-Host "请输入数字并回车").Trim()
    $wlan = Get-PrimaryWlanAdapter
    $ifaceName = if ($wlan) { $wlan.Name } else { $null }

    switch ($choice) {
        "6" {
            if (-not $ifaceName) {
                Write-Host "`n未检测到可用 Wi-Fi 网卡，无法安装。" -ForegroundColor Red
                Read-Host "按回车返回菜单"
                continue
            }
            Write-Host "`n正在安装「全自动防跳Ping守护」（零弹窗、开机自启）..." -ForegroundColor Yellow
            $applied = Apply-LowJitterParams -AdapterName $ifaceName

            $action = New-ScheduledTaskAction -Execute "wscript.exe" -Argument "`"$vbsPath`""
            $trigger = New-ScheduledTaskTrigger -AtLogOn -User $env:USERNAME
            $settings = New-ScheduledTaskSettingsSet `
                -AllowStartIfOnBatteries `
                -DontStopIfGoingOnBatteries `
                -StartWhenAvailable `
                -MultipleInstances IgnoreNew `
                -ExecutionTimeLimit ([TimeSpan]::Zero)
            $principal = New-ScheduledTaskPrincipal -UserId "$env:USERDOMAIN\$env:USERNAME" -LogonType Interactive -RunLevel Highest

            Register-ScheduledTask -TaskName $taskName -Action $action -Trigger $trigger -Settings $settings -Principal $principal -Description "检测到无畏契约启动自动关闭Wi-Fi后台扫描防跳Ping，退出游戏或断网自动恢复" -Force | Out-Null
            Start-ScheduledTask -TaskName $taskName
            Start-Sleep -Seconds 2

            Write-Host "`n安装并启动成功！" -ForegroundColor Green
            if ($applied.Count -gt 0) {
                Write-Host ("已同步应用低抖动网卡参数：{0}" -f ($applied -join "、")) -ForegroundColor Gray
            }
            Write-Host "以后无需手动打开本工具：启动游戏自动防跳Ping，退出游戏自动恢复日常 Wi-Fi。" -ForegroundColor Green
            Read-Host "按回车返回菜单"
        }
        "7" {
            Write-Host "`n正在卸载全自动守护..." -ForegroundColor Yellow
            Unregister-ScheduledTask -TaskName $taskName -Confirm:$false -ErrorAction SilentlyContinue
            Get-CimInstance Win32_Process -Filter "CommandLine LIKE '%auto_guard.ps1%'" -ErrorAction SilentlyContinue | ForEach-Object {
                Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue
            }
            if ($ifaceName) {
                netsh wlan set autoconfig enabled=yes interface="$ifaceName" | Out-Null
            }
            Write-Host "已卸载全自动守护并恢复 Wi-Fi 日常模式！" -ForegroundColor Green
            Read-Host "按回车返回菜单"
        }
        "1" {
            if (-not $ifaceName) {
                Write-Host "`n未检测到可用 Wi-Fi 网卡。" -ForegroundColor Red
                Read-Host "按回车返回菜单"
                continue
            }
            Write-Host "`n正在应用无线网卡低抖动参数（Wi-Fi 会短暂重连约 2~3 秒）..." -ForegroundColor Yellow
            $applied = Apply-LowJitterParams -AdapterName $ifaceName
            Start-Sleep -Seconds 3
            if ($applied.Count -gt 0) {
                Write-Host ("优化完成！已生效项：{0}，并已关闭网卡电源节能。" -f ($applied -join "、")) -ForegroundColor Green
            } else {
                Write-Host "已关闭网卡电源节能（当前驱动未暴露高级漫游/SMPS 注册表键，可正常使用选项 [6] 或 [2] 关闭后台扫描）。" -ForegroundColor Yellow
            }
            Read-Host "按回车返回菜单"
        }
        "2" {
            if (-not $ifaceName) {
                Write-Host "`n未检测到可用 Wi-Fi 网卡。" -ForegroundColor Red
                Read-Host "按回车返回菜单"
                continue
            }
            Write-Host "`n正在关闭 Windows WLAN 后台周期性自动扫描..." -ForegroundColor Yellow
            netsh wlan set autoconfig enabled=no interface="$ifaceName"
            Write-Host "已开启游戏模式！（注意：重启或睡眠前请选 [3] 恢复，或直接使用 [6] 自动守护）" -ForegroundColor Green
            Read-Host "按回车返回菜单"
        }
        "3" {
            if (-not $ifaceName) {
                Write-Host "`n未检测到可用 Wi-Fi 网卡。" -ForegroundColor Red
                Read-Host "按回车返回菜单"
                continue
            }
            Write-Host "`n正在恢复 Windows WLAN 后台自动扫描..." -ForegroundColor Yellow
            netsh wlan set autoconfig enabled=yes interface="$ifaceName"
            Write-Host "已恢复日常模式！" -ForegroundColor Green
            Read-Host "按回车返回菜单"
        }
        "4" {
            $gw = $null
            if ($ifaceName) {
                $gw = (Get-NetRoute -InterfaceAlias $ifaceName -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue | Select-Object -First 1).NextHop
            }
            if (-not $gw) {
                $gw = (Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue | Sort-Object RouteMetric | Select-Object -First 1).NextHop
            }
            if (-not $gw) { $gw = "192.168.1.1" }

            Write-Host ("`n开始连续 {0} 秒监测到路由器网关 ({1}) 的延迟，超过 {2}ms 将标红提示..." -f $pingSeconds, $gw, $spikeThreshold) -ForegroundColor Yellow
            $spikes = 0
            $maxMs = 0
            $ping = New-Object System.Net.NetworkInformation.Ping
            for ($i = 1; $i -le $pingSeconds; $i++) {
                try {
                    $r = $ping.Send($gw, 1000)
                    if ($r.Status -eq 'Success') {
                        $ms = $r.RoundtripTime
                        if ($ms -gt $maxMs) { $maxMs = $ms }
                        if ($ms -ge $spikeThreshold) {
                            $spikes++
                            Write-Host ("  [{0:00}/{1}] 跳峰警告！延迟 = {2} ms" -f $i, $pingSeconds, $ms) -ForegroundColor Red
                        } else {
                            Write-Host ("  [{0:00}/{1}] 正常: {2} ms" -f $i, $pingSeconds, $ms) -ForegroundColor DarkGray
                        }
                    } else {
                        $spikes++
                        Write-Host ("  [{0:00}/{1}] 丢包/超时: {2}" -f $i, $pingSeconds, $r.Status) -ForegroundColor Red
                    }
                } catch {
                    $spikes++
                    Write-Host ("  [{0:00}/{1}] 异常: {2}" -f $i, $pingSeconds, $_.Exception.Message) -ForegroundColor Red
                }
                Start-Sleep -Milliseconds 1000
            }
            Write-Host ("`n监测结束！{0} 秒内最高延迟: {1} ms，异常跳峰(>={2}ms)次数: {3}" -f $pingSeconds, $maxMs, $spikeThreshold, $spikes) -ForegroundColor Cyan
            Read-Host "按回车返回菜单"
        }
        "5" {
            if (-not $ifaceName) {
                Write-Host "`n未检测到可用 Wi-Fi 网卡。" -ForegroundColor Red
                Read-Host "按回车返回菜单"
                continue
            }
            Write-Host "`n正在恢复无线网卡默认参数..." -ForegroundColor Yellow
            Set-NicPropertyIfSupported $ifaceName "RoamAggressiveness" "2" | Out-Null
            Set-NicPropertyIfSupported $ifaceName "MIMOPowerSaveMode" "0" | Out-Null
            Set-NicPropertyIfSupported $ifaceName "ThroughputBoosterEnabled" "1" | Out-Null
            Set-NicPropertyIfSupported $ifaceName "CtsToItself" "0" | Out-Null
            Enable-NetAdapterPowerManagement -Name $ifaceName -ErrorAction SilentlyContinue
            netsh wlan set autoconfig enabled=yes interface="$ifaceName" | Out-Null
            Write-Host "已全部恢复默认参数并开启日常自动扫描！" -ForegroundColor Green
            Read-Host "按回车返回菜单"
        }
        "0" { exit }
    }
}