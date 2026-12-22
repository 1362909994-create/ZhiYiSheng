# 吱一声（ZhiYiSheng）— iOS 26 破静音语音寻机原型

无 Mac 开发方案（**Windows 写代码 + GitHub Actions `macos-26` 云端免费编译 `.ipa` + 侧载真机测试**）。

## 核心技术方案

- **息屏/扣屏 0 耗电监听**：借助系统原生 **Siri「始终听取」**（芯片级低功耗唤醒，顶部无麦克风橙点）。
- **锁屏免解锁触发**：`App Intents` + `AppShortcutsProvider`（`authenticationPolicy = .alwaysAllowed`）。
- **无视静音 / 专注模式响铃**：iOS 26 原生 **`AlarmKit`**，调度 2 秒后触发的系统级警报，支持系统闹钟音与内置高穿透提示音 `finder_ping.wav`。

---

## 零成本上手步骤（无需 Mac）

### 第 1 步：推送到 GitHub 触发云端编译

1. 在 GitHub 新建一个仓库（**公开仓库**可免费使用 GitHub Actions 的 `macos-26` 构建机）。
2. 在本目录打开 PowerShell 运行：

```powershell
git init
git add .
git commit -m "init: ZhiYiSheng iOS 26 AlarmKit MVP"
git branch -M main
git remote add origin https://github.com/<你的用户名>/<你的仓库名>.git
git push -u origin main
```

### 第 2 步：下载云端打好的 `.ipa`

1. 打开你的 GitHub 仓库 → 顶部点击 **Actions** → 点进最新的 `Build iOS IPA (ZhiYiSheng)` 任务。
2. 等待约 2~4 分钟显示绿色对勾后，滑到页面底部 **Artifacts**，下载 **`ZhiYiSheng-unsigned-ipa`** 并解压得到 `ZhiYiSheng-unsigned.ipa`。

### 第 3 步：在 Windows 上侧载装进 iPhone（要求 iOS 26+）

1. Windows 安装免费侧载工具 **Sideloadly**（https://sideloadly.io）或 **AltStore / SideStore**（需先装苹果官方 iTunes / Apple Devices 驱动）。
2. 数据线连接 iPhone，把 `ZhiYiSheng-unsigned.ipa` 拖进 Sideloadly，填入你的普通 Apple ID 点击 **Start** 自动签名安装（免费个人签名有效期 7 天，随时可续签）。
3. 首次打开前在 iPhone 完成两项授权：
   - `设置 → 通用 → VPN与设备管理` → 信任你的 Apple ID 开发者证书；
   - `设置 → 隐私与安全性 → 开发者模式` → 开启（按提示重启一次）。

### 第 4 步：真机实测破静音寻机

1. 打开桌面上的 **「吱一声」**，点击 **「授权系统破静音闹钟（AlarmKit）」** 并允许。
2. **先测按钮破静音**：把手机调成**静音 + 开启专注模式** → 点 **「5 秒后破静音测试响铃」** → 立刻按电源键锁屏，等待 5 秒验证破静音响铃。
3. **再测息屏语音唤醒**：
   - 打开 `设置 → 辅助功能 → Siri` → 开启 **「始终听取“Siri”」**；
   - 手机锁屏静音并倒扣在桌上，喊一句：
     - **「Siri，用吱一声找手机」**
     - **「Siri，吱一声快出来」**
     - **「Siri，吱一声你在哪」**

---

## 项目结构

- `project.yml`：XcodeGen 工程配置（自动生成 Xcode 项目，无需手建 `.xcodeproj`）
- `.github/workflows/build-ios.yml`：`macos-26` + Xcode 26 自动编译与无签名 `.ipa` 打包脚本
- `ZhiYiSheng/Sources/FinderAlarmManager.swift`：`AlarmKit` 权限与破静音响铃核心管理
- `ZhiYiSheng/Sources/FindPhoneIntent.swift`：Siri `AppIntent`（锁屏免解锁）与 `AppShortcutsProvider`
- `ZhiYiSheng/Sources/ContentView.swift`：授权、真机测试、音效切换与 Siri 引导界面
- `ZhiYiSheng/Resources/finder_ping.wav`：内置高穿透三连寻机提示音
