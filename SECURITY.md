# Security Policy / 安全说明

## 权限与原理透明说明

本工具全部由纯文本 PowerShell、VBScript 和批处理脚本组成，**不含任何闭源二进制文件、不联网、不读取游戏内存、不注入任何游戏进程**，仅调用 Windows 原生网络与计划任务接口：

1. `netsh wlan set autoconfig enabled=no/yes`：临时禁用/恢复 Windows WLAN 自动后台周期性扫描，避免每 60 秒左右的无线信道切换引起的延迟尖峰。
2. `Set-NetAdapterAdvancedProperty` / `Disable-NetAdapterPowerManagement`：将无线网卡漫游主动性、MIMO 节能模式等驱动参数设为低抖动值（菜单选项 `[5]` 可随时一键还原）。
3. `Register-ScheduledTask`：创建用户登录自动启动的轻量守护任务，用于检测游戏启动/退出并自动切换扫描状态（菜单选项 `[7]` 可随时彻底卸载）。

> 本工具仅优化 Windows 系统层面的无线网络行为，不触碰 Riot Vanguard 反作弊或任何游戏客户端文件。

## 漏洞反馈

如发现任何脚本逻辑缺陷或兼容性问题，请通过 GitHub Issues 提交反馈。