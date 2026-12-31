# Readeck for HarmonyOS

> [!IMPORTANT]
> **原生 ArkTS 版已停止维护。** 本仓库仅保留历史源码和构建说明。后续开发已转至 [Readeck-flutter-ohos](https://github.com/seabodylibra/Readeck-flutter-ohos)。请前往新仓库[下载最新版本](https://github.com/seabodylibra/Readeck-flutter-ohos/releases/latest)或[反馈问题](https://github.com/seabodylibra/Readeck-flutter-ohos/issues)。

基于 [Readeck Android](https://codeberg.org/readeck/readeck-android) 的社区移植，GPLv3，保留[上游许可](LICENSE)。停更时版本为 0.1.0（开发版）。当前包名 org.readeck.community.reader，发布前需确认开发者账号下可用的包名。

## 构建

本机通过 DevEco Studio DS-261.23567.138.36.2600851、SDK 26.0.0.105、内置 JBR、Node、ohpm 26.0.0.630 和 Hvigor 构建，Windows x64。应用无外部 ohpm 依赖。最低 HarmonyOS 26.0.0，因为原生 NetworkKit 的 PATCH 需要该版本。目录不同请传 -Studio 参数。

~~~powershell
pwsh -File build.ps1 -Studio 'D:\DevEco-Studio'
node --test scripts/check.mjs
python scripts/reader.py
python scripts/server.py
pwsh -File scripts/track.ps1 -FailOnChange
~~~

Release 输出为 [entry-default-unsigned.hap](entry/build/default/outputs/default/entry-default-unsigned.hap)。发布前请同时提供本版本完整对应源码和许可。不要分发 .upstream、.tools、构建缓存、IDE 配置和签名材料。Node 回归用 22.20，Python 回归用 3.14，阅读脚本使用默认路径的 Windows Edge。CI [工作流](.github/workflows/build.yml) 需在专用 Windows X64 自托管 runner 配置 deveco26 标签及同样的工具，使用可信分支。远端尚未运行。每周一 UTC 04:15 执行上游漂移检查。

## 签名与安装

1. 未签名文件无法直接安装。在本地独立工作副本用 DevEco Studio 打开项目，选择 API 26 手机或平板，启用开发者模式及 USB 调试，在设备端同意调试授权。用 SDK 的 hdc list targets 核实目标。
2. 在 File → Project Structure → Project → Signing Configs 选择 default 并开启 Automatically generate signature，登录自己的华为开发者账号并完成验证，应用配置。若包名冲突，将 AppScope/app.json5 中的 bundleName 改成账号下登记的值。签名配置可能写入根 build-profile.json5，勿将含签名配置的副本提交或公开。
3. 选择 entry 和已授权目标，使用 Run 生成调试签名并安装。也可在 Build 菜单构建 HAP 后用 hdc install 指向生成的 signed.hap。调试签名仅用于授权设备。公开发行需在 AppGallery Connect 为相同包名申请发布证书和发布 Profile，在 Signing Configs 配置匹配的密钥库和发布材料，切换 Release 后重新构建并核验签名。不要在聊天或脚本中传递密码。

## 使用

填写服务器 HTTPS 根地址，包含部署子路径，省略 /api。可用设备码打开浏览器授权后回到应用点击检查，也可使用个人 API 令牌。书架搜索支持 #标签，打开文章会缓存正文，更多菜单可改标题、标签、字号及笔记。记进度将当前百分比写回服务器。离线添加失败的链接保留在本机，恢复联网后手动重试。退出会清除本地数据及待添加队列。

## 交接

- [43 组上游映射及更新流程](docs/MAPPING.md)
- [当前进度、验证边界及已知问题](docs/STATUS.md)
- [隔离服务器回归](SERVER.md)
- [Android 结构清单](docs/android-analysis.json)

新检出无需 Android 仓库即可构建。重新分析时运行 git clone https://codeberg.org/readeck/readeck-android.git .upstream，再按 docs/android.rev 中的提交执行 git -C .upstream checkout --detach。指定工作流已安装在本机项目 .tools/skills，其他机器可按映射文档中的固定提交重新审查和安装。
