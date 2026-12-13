# Cleaning Helper · Mac 清洁助手

轻量的 macOS 菜单栏清洁工具。黑色遮罩配合键盘锁定，方便擦拭 Mac 的屏幕与键盘。

适用于 **Apple Silicon · macOS 15 及以上**。

## 下载与安装

从 [Releases](../../releases/latest) 下载 ZIP，解压后将 **Cleaning Helper.app** 移到“应用程序”。安装包仅在 Release 提供。

首次打开后，单击菜单栏的清洁图标，按照 macOS 提示授予辅助功能权限。之后点击图标即可打开控制面板。

## 功能

- 菜单栏常驻，图标随系统明暗外观适配。
- 全屏黑色清洁遮罩，支持多显示器。
- 清洁期间过滤键盘事件，点击屏幕中央按钮退出。
- 可选阻止系统及显示器因闲置自动休眠，退出时自动释放限制。
- 开启防休眠后，退出需要输入当前账户的 Mac 登录密码。
- 密码输入框直接显示在遮罩内，提供验证、取消、进度和错误提示。
- 控制面板提供权限重新检测、重启和退出。

## 使用
<img width="800" height="300" alt="image" src="https://github.com/user-attachments/assets/87d3848e-bbd2-4973-84dd-c144c572c128" />

1. 点击菜单栏图标打开控制面板。
2. 根据需要勾选“清洁期间停止休眠”，点击“开始清洁”。
3. 清洁完成后点击中央退出按钮；开启防休眠时输入登录密码，再点击“验证并退出”。
4. 如需退出程序，点击控制面板底部“退出”。

密码通过 macOS OpenDirectory 接口核验，不保存到文件、偏好或日志。输入密码期间会临时放行键盘，请暂停擦拭。

## 授权与更新

当前安装包使用本地临时签名，尚未进行 Developer ID 签名和 Apple 公证。系统可能要求在“系统设置 → 隐私与安全性”中允许打开。

更新前先退出旧进程，替换 App 后再运行。若辅助功能开关已打开，但键盘保护仍不可用，可先重启 App；仍无效时移除旧授权条目，再添加当前版本。临时签名随代码版本变化，无法保证跨版本沿用授权。

旧版进程名为 `ScreenClean`，当前进程名为 `CleaningHelper`。

## 边界

黑色遮罩不是关闭显示器背光，也不是 macOS 系统锁屏。电源键、Touch ID、合盖、低电量和系统保留操作仍由 macOS 处理。强制结束进程或系统终止仍会撤掉遮罩并释放防休眠限制。

防休眠选项默认关闭。无密码账户不适合启用密码退出模式。

## 从源码构建

需要 macOS、Xcode 及其命令行工具，无第三方库依赖。

```sh
zsh build.sh
```

输出位于 `dist/`，构建过程生成 App 图标及菜单栏模板图标。固定签名证书可通过 `SCREEN_CLEAN_SIGNING_IDENTITY` 指定；未指定时采用临时签名。

## 测试

```sh
mkdir -p build
swiftc Sources/KeyboardAccess.swift Sources/SleepInhibitor.swift Sources/ExitPolicy.swift Sources/PasswordVerifier.swift Tests/main.swift -framework IOKit -framework OpenDirectory -o build/checks
build/checks
```

测试覆盖键盘过滤能力判断、防休眠请求释放及回滚、受保护退出条件和空密码拒绝。测试不收集真实密码，不替代不同设备和系统版本的交互验证。

## 实现与依赖

使用 Swift、SwiftUI、AppKit、Core Graphics、IOKit 和 OpenDirectory。应用图标为本项目生成素材，菜单栏图标由 `Tools/MakeMenuIcon.swift` 绘制。无第三方代码依赖。
