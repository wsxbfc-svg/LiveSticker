# LiveSticker 原生 iPhone 项目（免费云构建版）

这是原生 SwiftUI iOS 项目，目标 iOS 17+。它尝试直接通过 PhotoKit 读取 Live Photo 的 `.pairedVideo` 资源，逐帧使用 Vision `VNGenerateForegroundInstanceMaskRequest` 抠图，再用 ImageIO 编码 GIF。

## 当前交付内容

- `LiveSticker/`：iOS App 源代码。
- `project.yml`：XcodeGen 项目配置。
- `codemagic.yaml`：Codemagic macOS 云端构建工作流，生成**未签名 IPA**。

> 这是开发版 MVP，尚未在真实 Xcode 环境完成编译和真机验收。云构建成功后才会有 IPA；不能把源码 ZIP 当成可安装 App。

## 免费安装流程（Windows 11 + 普通 Apple ID）

### A. 云端编译

1. 解压项目 ZIP。
2. 在 GitHub 网页创建一个 Private repository，例如 `LiveSticker`。
3. 将解压后的项目文件和文件夹上传到仓库根目录，确保 `codemagic.yaml` 位于根目录。
4. 注册/登录 Codemagic，使用 GitHub 账号连接该 Private repository，并添加 iOS App。
5. 在 Codemagic 的 Workflows 中选择 `livesticker_unsigned_ipa`，启动 Build。
6. 构建成功后，在 Build 页面 Artifacts 下载 `LiveSticker-unsigned.ipa`。

Codemagic 个人免费档当前提供每月 500 分钟 macOS M2 构建时间；超出额度可能收费。请不要启用付费超额计费。详情： https://docs.codemagic.io/billing/pricing/

### B. Windows 11 本地签名

1. 从官方站点下载 Sideloadly：https://sideloadly.io/
2. 安装 Apple 官方网页版本的 iTunes 和 iCloud（不要使用 Microsoft Store 版本，按 Sideloadly 当前说明操作）。
3. 启动 Sideloadly，选择下载的 `LiveSticker-unsigned.ipa`，输入自己的 Apple ID，执行签名/安装。
4. Apple ID 密码和验证码只在你自己的电脑上按工具流程输入；不要发送给任何人，也不要发给 ChatGPT。
5. iPhone 上如提示开启开发者模式，前往“设置 > 隐私与安全性 > 开发者模式”；首次启用可能需要重启。随后在“设置 > 通用 > VPN 与设备管理”信任对应开发者。

### C. 关于没有 USB 数据线

**关键限制：Sideloadly 的官方 Wi-Fi 侧载流程要求先通过 USB 连接并完成一次配对**，之后才能通过同一 Wi-Fi 网络发现设备。自动刷新也要求电脑通过已配置的 Wi-Fi 配对或 USB 发现 iPhone。

因此：
- 如果这台 iPhone 以前已经和这台 Windows 电脑完成 iTunes Wi-Fi 同步配对，可以先尝试无线发现。
- 如果从未配对过，单靠当前的无线网络通常不能完成首次配对。需要借一根兼容数据线（只需首次配对/安装时使用），或使用此前已经配对过的电脑。
- 不要相信所谓“仅凭 Apple ID 就能远程完成首次 Wi-Fi 配对”的教程。

Sideloadly 官方 FAQ： https://sideloadly.io/faq

### D. 免费签名的限制

- 普通 Apple ID 的个人开发签名通常每 7 天需要重新签名/刷新。
- Sideloadly 的自动刷新守护程序需要 Windows 电脑运行，并在 iPhone 被 USB 或已配对 Wi-Fi 检测到时执行刷新。
- 这是个人测试侧载，不是 App Store 发布；免费账号还有设备/App 数量限制。

## 重要的 MVP 限制

- 目前只取 Live Photo 动态的前约 2.6 秒，目标 8 fps，最大帧宽约 360 px。
- 抠图依赖 iOS 17 Vision 系统接口；复杂背景、多人、发丝边缘可能不理想。
- 当前描边和 GIF 透明度处理仍属于初版，需要真机测试和迭代。
- PhotosPicker 选取与 PhotoKit 根据资产标识读取配对视频的行为，需在实际 iOS 设备上验证；部分 iCloud 优化照片可能需要先下载原片。

## 安全提醒

- 不要把 Apple ID 密码、验证码、签名证书私钥或恢复密钥上传到 GitHub/Codemagic。
- 仓库建议设为 Private。
- 不要启用 Codemagic 付费超额构建，先使用免费额度验证流程。
