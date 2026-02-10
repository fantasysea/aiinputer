# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## 项目简介

爱依（aiyi）是一款桌面端 AI 语音输入法，支持 macOS 和 Windows。通过全局热键触发录音，使用本地 sherpa-onnx 模型进行离线语音识别，可选调用 LLM API 对识别结果进行纠错，最后将文本注入到当前焦点应用。

## 常用命令

```bash
# 获取依赖
flutter pub get

# 静态分析
flutter analyze

# 运行单元测试
flutter test

# 运行单个测试文件
flutter test test/model_manager_test.dart

# 运行集成测试（需真机或模拟器）
flutter test integration_test/

# macOS 构建与运行
flutter run -d macos

# Windows 构建与运行
flutter run -d windows

# 发布构建
flutter build macos --release
flutter build windows --release
```

## 架构概览

```
lib/
├── main.dart                 # 应用入口，初始化窗口与服务
├── app/
│   ├── app.dart              # MaterialApp 配置与主题
│   ├── app_controller.dart   # 核心状态管理，协调各服务
│   └── app_state.dart        # 状态枚举（idle/recording/recognizing/correcting/done/error）
├── services/
│   ├── asr/
│   │   ├── sherpa_onnx_service.dart   # 语音识别服务，通过 FFI 调用 sherpa-onnx
│   │   ├── sherpa_onnx_bindings.dart  # FFI 绑定定义
│   │   ├── model_manager.dart         # 模型下载、解压、注册
│   │   └── model_catalog.dart         # 可用模型列表
│   ├── storage/
│   │   ├── settings_store.dart        # 应用设置持久化
│   │   └── history_store.dart         # 识别历史存储
│   ├── audio_recorder_service.dart    # 麦克风录音
│   ├── correction_service.dart        # LLM 纠错服务
│   ├── hotkey_service.dart            # 全局热键注册
│   ├── tray_service.dart              # 系统托盘
│   ├── inject/
│   │   └── text_injector.dart         # 文本注入（通过 MethodChannel 调用原生）
│   └── models.dart                    # 数据模型定义
└── ui/
    ├── floating_window.dart           # 浮窗 UI（录音状态、波形）
    ├── waveform_painter.dart          # 波形绘制
    └── pages/
        ├── settings_page.dart         # 设置页面
        ├── history_page.dart          # 历史记录页面
        └── model_manager_page.dart    # 模型管理页面
```

## 关键设计

### 窗口模式
浮窗与面板共用同一窗口实例。录音时显示小浮窗（140x80，置顶、无边框），打开设置/历史/模型管理时切换为普通面板窗口（可调整大小、有标题栏）。切换逻辑在 `AppController._prepareFloatingWindow()` 和 `_preparePanelWindow()` 中实现。

### sherpa-onnx 集成
- 运行库按平台放置在 `runtime/sherpa-onnx/<platform>/`（macos/windows）
- 加载时优先扫描 `runtime/sherpa-onnx/`、`third_party/sherpa-onnx/`、应用 Frameworks/Resources 目录
- 可在设置中指定自定义 `nativeLibraryPath`
- 模型下载后存放在 `~/Library/Application Support/aiyi/models/`（macOS）

### 文本注入
通过 MethodChannel `aiyi/input` 调用原生代码实现。支持两种模式：
- `paste`：写入剪贴板后模拟 Cmd/Ctrl+V
- `type`：逐字符模拟键盘输入

需要辅助功能权限（macOS）或输入监控权限。

### LLM 纠错
调用 OpenAI 兼容 API 进行语音识别结果纠错。配置项：`apiBaseUrl`、`apiKey`、`apiModel`。纠错开关 `correctionEnabled` 可通过托盘菜单快速切换。

## 平台要求

- Flutter SDK ^3.8.1
- macOS 部署目标 >= 10.15（Podfile 与 Xcode 项目需同步）
- Windows 需配置对应的 sherpa-onnx DLL

## 测试

- 单元测试位于 `test/`
- 集成测试位于 `integration_test/`
- 测试前确保 `flutter pub get` 已执行
