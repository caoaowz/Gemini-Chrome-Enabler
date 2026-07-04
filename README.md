# Gemini Chrome Enabler

[中文](#chinese) | [English](#english)

---

<a name="chinese"></a>

## Gemini Chrome Enabler — Chrome 中启用 Google Gemini

> **100% 本地运行，不联网，不收集数据。** | 适用于 **Chrome 150+** | **Windows**

一个 PowerShell 脚本，强制在 Chrome 中启用 Google Gemini（GLIC）功能。  
解决非美国用户（特别是中国用户）因 **Chrome 客户端国家/地区检测** 而无法使用 Gemini 的问题。

### 原理

Chrome 的 Gemini 功能默认通过以下方式限制地区：

| 限制层 | 位置 | 本脚本的处理 |
|---|---|---|
| **Chrome Labs 实验标志** | `Local State` → `enabled_labs_experiments` | ✅ 注入 5 个 `glic*` 标志 |
| **地区/语言** | `Local State` → `intl.app_locale`, `variations_safe_seed_locale` | ✅ 设为 `en-US` |
| **永久国家代码** | `Local State` → `browser.permanent_country` | ✅ 设为 `us` |
| **安装时国家 ID** | `Preferences` → `countryid_at_install` | ✅ 改为 24428 (US) |
| **首次体验（FRE）** | `Preferences` → `glic.completed_fre` | ✅ 标记为已完成 |
| **功能上线状态** | `Preferences` → `glic.rollout_eligibility` | ✅ 标记为可用 |
| **命令行过滤** | Chrome 启动参数 | ✅ `--disable-features=GlicCountryFiltering,GlicLocaleFiltering` |
| **服务端检查** | Google 账号 / IP 地区 | ⚠️ 需要 VPN + 美区账号 |

### 使用方法

#### 方法一：双击运行（推荐）

1. 下载本仓库的 ZIP 并解压
2. 双击 **`gemini.bat`**（或右键 → 以管理员身份运行）
3. 脚本会自动：
   - 备份 Chrome 配置文件
   - 修改 Local State 和 Preferences
   - 在桌面创建 **Chrome (Gemini).lnk** 快捷方式
4. **关闭所有 Chrome 窗口**
5. 双击桌面 **Chrome (Gemini)** 快捷方式启动
6. 在地址栏输入 `chrome://glic/` 测试
7. 或查看右上角账户头像旁是否有 Gemini 图标

#### 方法二：PowerShell 直接运行

```powershell
# 以管理员身份打开 PowerShell，然后：
cd 解压目录
.\gemini.ps1

# 仅查看（不修改）：
.\gemini.ps1 -DryRun

# 跳过快捷方式创建：
.\gemini.ps1 -NoShortcut
```

#### 方法三：手动使用命令行参数

你也可以直接用 Chrome 的原始快捷方式，加上以下参数：

```cmd
chrome.exe ^
  --enable-features=GlicActor,GlicLiveMode,GlicRollout,GlicContextMenu,GlicWarming ^
  --disable-features=GlicCountryFiltering,GlicLocaleFiltering,GlicUserStatusCheck ^
  --glic-always-skip-fre
```

### 项目结构

```
gemini-chrome-enabler/
├── gemini.ps1          # 主脚本（PowerShell）
├── gemini.bat          # 双击启动器（批处理）
├── README.md           # 本文件
├── .gitignore
└── screenshots/        # （可选）截图
```

### 安全说明

- ✅ **完全离线运行** — 不联网、不上传任何数据
- ✅ **自动备份** — 会在 Chrome 配置同目录生成 `.bak` 备份
- ✅ **可回滚** — 删除或重命名备份文件即可恢复原配置
- ✅ **透明代码** — 所有修改一目了然，欢迎审查

### 回滚方法

如果出现问题：

```powershell
# 关闭 Chrome 后执行：
Copy-Item "$env:LOCALAPPDATA\Google\Chrome\User Data\Local State.bak" `
          "$env:LOCALAPPDATA\Google\Chrome\User Data\Local State" -Force
Copy-Item "$env:LOCALAPPDATA\Google\Chrome\User Data\Default\Preferences.bak" `
          "$env:LOCALAPPDATA\Google\Chrome\User Data\Default\Preferences" -Force
```

### 已知限制

- ⚠️ Google **服务端** 仍可能根据你的 IP 地址或 Google 账号的地区进行限制
- ⚠️ 如果客户端修改后仍然无法使用，请尝试：
  - 使用 **VPN 连接到美国**
  - 使用 **美区 Google 账号**
  - 检查你的账号是否有 `can_use_gemini_in_chrome` 权限
- ⚠️ 目前仅支持 **Windows**

### 测试环境

- Chrome 150.0.7871.47 — ✅ 验证通过
- Windows 11 — ✅ 验证通过

### 免责声明

本项目为社区逆向工程产物，与 Google 公司无关。Gemini 功能的具体可用性取决于 Google 服务端策略。本工具仅修改 Chrome 客户端配置，不保证一定能成功启用服务端限制的功能。

---

<a name="english"></a>

## Gemini Chrome Enabler

A PowerShell script to force-enable Google Gemini (GLIC) in Chrome 150+ on Windows.  
Bypasses Chrome's client-side country/locale gating for non-US users.

### Usage

```powershell
# Run as Administrator in PowerShell:
.\gemini.ps1

# Dry-run (see what would change without modifying anything):
.\gemini.ps1 -DryRun

# Skip desktop shortcut creation:
.\gemini.ps1 -NoShortcut
```

Or double-click **`gemini.bat`**.

After running:
1. Close all Chrome windows
2. Double-click the **`Chrome (Gemini)`** desktop shortcut
3. Navigate to `chrome://glic/` to test
4. Check the toolbar for the Gemini icon

### What it does

| Item | Change |
|---|---|
| GLIC lab experiments | Injects 5 `glic*` flags into `Local State` |
| Locale | Sets `app_locale` / `variations_safe_seed_locale` to `en-US` |
| Permanent country | Sets `browser.permanent_country` to `us` |
| Install country ID | Changes `countryid_at_install` to `24428` (US) |
| First-run experience | Marks `glic.completed_fre = 1` |
| Rollout eligibility | Sets `glic.rollout_eligibility = true` |
| CLI bypass | Adds `--disable-features=GlicCountryFiltering,GlicLocaleFiltering` |
| Desktop shortcut | Creates `Chrome (Gemini).lnk` with all bypass flags |

### Known limitations

- Server-side restrictions (IP geo, Google account region) still apply
- If it doesn't work, try **VPN to US** + **US Google account**
- Windows only
