# Kumu

Kumu 是一个 macOS 剪贴板工具，当前项目使用 Tuist 管理工程，主要技术栈是 SwiftUI + SwiftData。

这份 README 重点整理了开发时最常用的信息，尤其是数据目录位置，方便你在调试时一键清空本地数据。

## 快速开始

项目提供了 mise 任务，可以像 `npm run dev` 一样使用：

```bash
mise trust
mise run dev
```

首次使用时需要先执行一次 `mise trust`，确认信任本项目的 `mise.toml`。

常用任务：

```bash
mise run generate
mise run build
mise run release
mise run test
```

生成工程：

```bash
mise run generate
```

Debug 构建：

```bash
mise run build
```

Release 构建：

```bash
mise run release
```

## 数据存储目录

应用数据根目录由 bundle id 决定，代码位置见 [Constants.swift](/Users/max/Developer/xcode/Kumu/Kumu/Sources/Utils/Constants.swift) 和 [ModelConfiguration.swift](/Users/max/Developer/xcode/Kumu/Kumu/Sources/Models/ModelConfiguration.swift)。

### Debug 版

Application Support 目录：

```bash
~/Library/Application\ Support/com.0xtangerine.kumu-debug
```

展开后通常会包含：

```text
~/Library/Application Support/com.0xtangerine.kumu-debug/
├── Data/
│   └── Kumu.store
└── PasteboardImages/
```

对应说明：

- `Data/Kumu.store`：SwiftData 持久化数据库
- `PasteboardImages/`：保存剪贴板图片文件

UserDefaults plist：

```bash
~/Library/Preferences/com.0xtangerine.kumu-debug.plist
```

### Release 版

Application Support 目录：

```bash
~/Library/Application\ Support/com.0xtangerine.kumu
```

展开后通常会包含：

```text
~/Library/Application Support/com.0xtangerine.kumu/
├── Data/
│   └── Kumu.store
└── PasteboardImages/
```

UserDefaults plist：

```bash
~/Library/Preferences/com.0xtangerine.kumu.plist
```

## 一键删除本地数据

删除 Debug 版全部本地数据：

```bash
rm -rf ~/Library/Application\ Support/com.0xtangerine.kumu-debug \
       ~/Library/Preferences/com.0xtangerine.kumu-debug.plist
```

删除 Release 版全部本地数据：

```bash
rm -rf ~/Library/Application\ Support/com.0xtangerine.kumu \
       ~/Library/Preferences/com.0xtangerine.kumu.plist
```

如果你只想清空历史记录和图片，但保留偏好设置，可以只删 `Application Support` 目录。

## 项目结构

```text
Kumu/
├── Sources/
│   ├── Models/        # SwiftData 模型与持久化配置
│   ├── Services/      # 剪贴板监听、存储、粘贴、快捷键等服务
│   ├── Storage/       # 图片文件存储、Defaults 键定义
│   ├── Views/         # 主窗口、偏好设置、调试窗口
│   └── Utils/         # 常量、工具方法、通知、颜色转换等
├── Resources/         # 资源文件、音效、文案
└── Tests/             # 单元测试
```

## 当前数据落盘逻辑

- 文本、富文本、链接、文件记录、Space 信息存进 SwiftData
- 图片缩略图会进入数据库，原始图片文件会额外写入 `PasteboardImages/`
- 用户偏好使用 `UserDefaults` / `Defaults` 库保存

和这部分最相关的代码：

- [Constants.swift](/Users/max/Developer/xcode/Kumu/Kumu/Sources/Utils/Constants.swift)
- [ModelConfiguration.swift](/Users/max/Developer/xcode/Kumu/Kumu/Sources/Models/ModelConfiguration.swift)
- [ImageFileStorage.swift](/Users/max/Developer/xcode/Kumu/Kumu/Sources/Storage/ImageFileStorage.swift)
- [Defaults.swift](/Users/max/Developer/xcode/Kumu/Kumu/Sources/Storage/Defaults.swift)

## 常见排查

应用看起来“有脏数据”时，可以按下面顺序处理：

1. 先退出 Kumu
2. 删除对应环境的数据目录和 plist
3. 重新启动应用

如果只是想确认当前运行环境的数据目录：

- Debug bundle id：`com.0xtangerine.kumu-debug`
- Release bundle id：`com.0xtangerine.kumu`

应用启动时也会在日志里打印 Application Support 目录，相关代码见 [KumuApp.swift](/Users/max/Developer/xcode/Kumu/Kumu/Sources/KumuApp.swift#L16)。

## 备注

- Debug 和 Release 数据彼此隔离
- 测试或调试“首次启动逻辑”时，建议同时删除 `Application Support` 和 `Preferences plist`
- 如果 SwiftData 持久化失败，代码会回退到内存存储；这种情况下历史记录不会持久化
