# 小龙娘 · GPT Dragon Pet for macOS

一只在 Mac 桌面陪你工作的白发小龙娘。Codex 开始处理任务时，她会拿出电脑敲键盘，忙完后拍手庆祝。平时可以摸摸她的头，或者把她拖到屏幕角落打个盹。

![小龙娘的待机、打字、庆祝和休息姿态](Art/poses.svg)

用 Swift、AppKit 和 Metal 实现。动画目标为 60 FPS，支持 30 FPS 省电模式。程序可以独立离线运行，无需 API Key 或 Live2D 运行库。

## 下载与安装

**[直接下载小龙娘 v1.0.1 · macOS 安装包（DMG）](https://github.com/rainbow258/gpt-dragon-pet-macos/releases/download/v1.0.1/GPT-Dragon-Pet-v1.0.1-macOS-arm64.dmg)**　·　[发布说明与 SHA-256 校验值](https://github.com/rainbow258/gpt-dragon-pet-macos/releases/tag/v1.0.1)

适用于 Apple Silicon（M 系列芯片）和 macOS 14 或更高版本。无需编译，也可以在没有安装 Codex 的 Mac 上使用。

v1.0.1 修复了挥手时手指扭曲、庆祝时手掌被拉长的问题。点衣服看她挥手，双击看她轻拍两下。

如果已安装旧版，先从菜单栏退出小龙娘，再用新版替换原来的应用。

1. 打开下载的 DMG，将「小龙娘」拖入 Applications（应用程序），然后推出磁盘映像。
2. 在「应用程序」里打开小龙娘。她会出现在桌面右下角，点菜单栏头像可以调整设置或退出。

本版采用本地签名，未经 Apple Developer ID 签名或公证。如果首次启动提示无法验证开发者，请先确认文件来源和校验值，再参考 [Apple 的安全打开说明](https://support.apple.com/zh-cn/102445)。

## 从源码构建（可选）

在 macOS 27 上做过本机构建测试。首次构建需要安装 Apple 命令行工具。可以在终端运行 `xcode-select --install` 安装。

[下载源码 ZIP](https://github.com/rainbow258/gpt-dragon-pet-macos/archive/refs/heads/main.zip) 并解压。在终端输入 `cd `，保留末尾的空格，把解压后的文件夹拖进终端，按回车。然后运行

```sh
bash build.sh
open "build/小龙娘.app"
```

构建脚本会从图集中提取原画、生成图标、编译并在本地签名，然后自动运行自检。需要长期使用时，将 `build` 里的「小龙娘.app」拖到「应用程序」即可。启动后看屏幕右下角和菜单栏，程序不会在 Dock 常驻图标。

## 和她互动

| 操作 | 效果 |
| --- | --- |
| 点头顶或用鼠标在头顶来回轻扫 | 笑起来，冒出爱心 |
| 点脸、点衣服、双击 | 分别触发害羞、挥手和庆祝 |
| 按住拖动 | 移动桌宠并记住位置 |
| 右键点角色，或点菜单栏头像 | 选择状态、尺寸、鼠标穿透、隐藏或退出 |

只想看打字时，选「一直敲键盘」。打开「鼠标穿透」后，点菜单栏头像就能恢复鼠标互动。找不到她时，选「回到主屏右下角」。

## Codex 联动与隐私

默认的「跟随 Codex 任务」模式只读检查本机 `$CODEX_HOME/sessions`（默认 `~/.codex/sessions`）下近期的 JSONL 会话文件，按任务开始和结束事件切换动作。程序不保存聊天内容或鼠标轨迹，也不会把这些信息发送到网络。选择「自由活动」「一直敲键盘」或「打瞌睡」可停止检查会话文件。

联动依赖本地事件记录。程序检查本地时间和 UTC 下今天、昨天的目录，忽略超过 15 分钟没有更新的文件。较早创建的会话、远程任务或缺失的事件可能导致状态不准确。任务取消也可能触发庆祝。

## 开发

- `Sources/Animation.swift` 控制表情和动作切换，`Resources/Rig.metal` 控制头发、眼睛、手和翅膀的实时运动。
- `Sources/Activity.swift` 读取本地任务事件，`Sources/Checks.swift` 使用临时测试数据验证事件处理和桌宠状态。
- `Art/poses.svg` 内嵌 8 张原尺寸透明 PNG。构建时由 `Engine/Icon.swift` 提取并生成应用图标。
- 安装 FFmpeg 后运行 `bash preview.sh`，即可在 `Preview/` 生成 12 秒的 MP4 和 GIF 演示。也可以通过 `FFMPEG` 指定可执行文件路径。

## 素材来源

角色帧来自 [weit0529/gpt-pet](https://github.com/weit0529/gpt-pet)，上游项目注明参考了社区创作者 ZipZipPipe 和这个刀子真甜的作品。随附的 [MIT 许可及版权声明](Resources/LICENSE) 适用于上游提供的素材。本项目是社区桌宠，与 OpenAI 无隶属关系。
