# Valorant Wi-Fi Ping Guard（打瓦 Wi-Fi 防跳 Ping 工具）

[![Platform](https://img.shields.io/badge/Platform-Windows%2010%20%2F%2011-0078D6)](#)
[![Shell](https://img.shields.io/badge/Built%20with-PowerShell-5391FE)](#)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

专为 **Windows Wi-Fi 玩家**（尤其是《无畏契约 / VALORANT》等高敏感度 FPS 游戏）打造的轻量级防跳 Ping 优化与全自动后台守护工具。  
A lightweight, open-source Windows PowerShell tool that eliminates periodic Wi-Fi ping spikes in **VALORANT** (and other competitive FPS games) by automatically pausing Windows WLAN background scanning during gameplay and optimizing wireless adapter jitter settings.

---

## 为什么用 Wi-Fi 打瓦每隔 ~60 秒就莫名跳一次 Ping？

即使你的网速很快、路由器就在旁边，Windows 系统的 **WLAN AutoConfig 服务** 默认每隔约 60 秒就会强制让无线网卡切出当前信道去后台扫描周边 Wi-Fi 热点。切信道的那几十到几百毫秒内，游戏数据包无法正常收发，表现为**周期性卡顿、瞬间瞬移或丢包**。此外，无线网卡默认的漫游灵敏度与 MIMO 节能（SMPS）也会加剧延迟抖动。

直接手动运行 `netsh wlan set autoconfig enabled=no` 虽然有效，但重启/睡眠后会导致 Wi-Fi 无法自动重连。**本工具通过零弹窗后台守护自动解决这个痛点：进游戏自动关闭后台扫描，退游戏或断网瞬间自动恢复！**

---

## 核心功能 / Key Features

- **全自动无感守护（推荐）**：一键注册开机自启守护任务（单实例互斥锁、零黑框弹窗），检测到《无畏契约》进程启动自动关闭 WLAN 后台扫描；游戏退出、断网、睡眠或重启时自动恢复 `autoconfig=yes`，永不影响日常连网。
- **网卡低抖动参数一键调优**：自动识别中/英文系统下的主无线网卡（`WLAN` / `Wi-Fi`），针对支持相应高级属性的网卡（如 Intel AX101 / AX200 / AX201 / AX210 等）优化：
  - 漫游主动性（`RoamAggressiveness`）→ 最低
  - MIMO 节能模式（`MIMOPowerSaveMode`）→ 无 SMPS（彻底关闭节能）
  - 吞吐量助推器（`ThroughputBoosterEnabled`）→ 关闭（降低突发抖动）
  - 保护模式（`CtsToItself`）→ 启用
  - 禁用网卡电源管理休眠
- **代理 TUN 虚拟网卡冲突检测**：自动检测 Clash / Mihomo / Sing-Box 等活跃 TUN 虚拟网卡并给出提醒。
- **60 秒网关跳峰实测工具**：内置连续 Ping 路由器网关检测，超过阈值（默认 `15ms`）实时标红统计，优化前后效果立竿见影。
- **100% 纯脚本、可一键还原**：不注入游戏、不碰反作弊（Vanguard），所有网卡改动与自启守护均可随时通过菜单一键恢复出厂设置与卸载。

---

## 快速开始 / Quick Start

1. 点击页面右上角 **Code → Download ZIP** 下载并解压到任意**长期保留的文件夹**（如 `D:\Tools\valorant-wifi-ping-guard`，安装自动守护后请勿移动该文件夹）。
2. 双击根目录的 **`启动-打瓦WiFi防跳Ping工具.bat`**（系统弹窗请求管理员权限时点「是」）。
3. 在菜单中输入 **`6`** 并按回车，一键安装「全自动守护」即可：
   - 以后什么都不用手动点，直接开游戏就会自动生效，退出游戏自动恢复日常 Wi-Fi。
4. 想测试优化效果，在菜单中输入 **`4`** 跑 60 秒网关延迟实测。

### 菜单功能一览

| 选项 | 功能说明 |
| :---: | :--- |
| `[6]` | **一键安装「全自动守护」**（推荐：同步优化网卡参数 + 开机静默守护） |
| `[7]` | 卸载全自动守护并恢复 Wi-Fi 日常模式 |
| `[1]` | 仅应用无线网卡低抖动参数（不装后台守护） |
| `[2]` | 手动开启游戏模式（关闭后台扫 Wi-Fi） |
| `[3]` | 手动恢复日常模式（恢复后台扫 Wi-Fi） |
| `[4]` | 实测 60 秒路由器网关延迟，抓跳峰 |
| `[5]` | 一键恢复无线网卡默认参数与日常扫描 |

---

## 扩展到其他 FPS 游戏 / Extend to Other Games

编辑根目录的 [`config.json`](config.json)，在 `targetProcesses` 中添加其他游戏的进程名（不含 `.exe`）即可，例如 CS2、Apex Legends、永劫无间等：

```json
{
  "targetProcesses": [
    "VALORANT-Win64-Shipping",
    "VALORANT",
    "cs2",
    "r5apex"
  ],
  "pollIntervalSeconds": 5,
  "pingTestSeconds": 60,
  "spikeThresholdMs": 15,
  "maxLogLines": 50
}
```

修改后，重新在菜单执行 `[7]` 卸载再执行 `[6]` 启动，即可生效。

---

## 目录结构 / Repository Layout

```text
.
├── 启动-打瓦WiFi防跳Ping工具.bat   # 一键管理员启动入口
├── config.json                     # 监听进程名、轮询间隔与测速阈值配置
├── scripts/
│   ├── opt.ps1                     # 交互式优化与管理菜单
│   ├── auto_guard.ps1              # 后台自动守护核心脚本
│   └── run_auto_guard.vbs          # 零弹窗静默启动封装
├── SECURITY.md                     # 权限与安全机制透明说明
├── LICENSE                         # MIT 开源协议
└── README.md
```

---

## 常见问题 / FAQ

**Q：会被 Riot Vanguard / 反作弊误判吗？**  
A：不会。脚本只读取进程列表中是否存在游戏进程名，并调用 Windows 自带 `netsh wlan` 和网卡属性 API，完全不读写游戏内存、不修改游戏文件、不抓包。详见 [`SECURITY.md`](SECURITY.md)。

**Q：不是 Intel 网卡（比如 Realtek / 联发科 MT7921 / 高通）能用吗？**  
A：可以用。核心防跳 Ping 功能（`netsh wlan set autoconfig` 自动开关）与网卡品牌无关，适用于所有 Windows 10/11 无线网卡；网卡高级属性项则会自动检测驱动是否支持，不支持的属性会自动跳过，不会报错。

**Q：安装后移动或删除了这个文件夹怎么办？**  
A：移动前先打开工具选 `[7]` 卸载守护任务，移动到新目录后再选 `[6]` 重新安装即可。

---

## English Summary

**Valorant Wi-Fi Ping Guard** fixes the notorious periodic (~60s) Wi-Fi lag spikes on Windows 10/11 caused by the WLAN AutoConfig background scan and aggressive wireless power-saving settings.

- **Zero-window background daemon**: Automatically runs `netsh wlan set autoconfig enabled=no` when `VALORANT` launches, and immediately restores `enabled=yes` upon exit or disconnect (preventing broken auto-reconnect after reboot/sleep).
- **One-click NIC low-jitter tuning**: Automatically detects your active `WLAN` / `Wi-Fi` interface and tunes `RoamAggressiveness`, `MIMOPowerSaveMode` (No SMPS), `ThroughputBoosterEnabled`, `CtsToItself`, and Power Management when supported by the driver.
- **Built-in 60s gateway latency spike tester** & **active Clash/Mihomo TUN conflict warning**.
- **Fully transparent & reversible**: Pure PowerShell + VBScript, MIT licensed, zero binaries, zero telemetry.

Run `启动-打瓦WiFi防跳Ping工具.bat` as Administrator and press **`6`** to install the auto guard (or **`7`** / **`5`** to cleanly uninstall and restore defaults).

---

## License

Released under the [MIT License](LICENSE).