# Flutter 客户端实现说明

| 项目 | 内容 |
|------|------|
| 文档版本 | v1.0 |
| 更新日期 | 2026-06-12 |
| 技术栈 | Flutter 3.35 + livekit_client |
| 代码目录 | `app/` |
| 对齐文档 | [PRD-语音对话助手.md](./PRD-语音对话助手.md) 首期两页 |

---

## 1. 概述

首期 Flutter 客户端实现了 PRD 要求的两个页面：

| 页面 | 文件 | 说明 |
|------|------|------|
| **对话页** | `lib/pages/chat_page.dart` | 消息流、文字输入、按住说话、语音通话入口 |
| **语音通话页** | `lib/pages/voice_call_page.dart` | 全屏通话 UI、状态展示、波形动效、挂断 |

通过 `ApiService` 对接 Go 后端（见 [后端实现说明.md](./后端实现说明.md)），语音通话通过 `livekit_client` 连接 LiveKit Server。

**尚未实现（依赖后续 Agent）：**

- 通话中 Agent 实时语音回复（需独立部署 LiveKit Agent）
- 登录页、会话列表、设置页

---

## 2. 技术选型

| 依赖 | 用途 |
|------|------|
| `http` | 调用 Go API |
| `livekit_client` | 实时语音通话 |
| `record` | 按住说话录音 |
| `audioplayers` | 播放语音消息 |
| `permission_handler` | 麦克风权限 |
| `path_provider` | 录音临时文件路径 |

---

## 3. 项目结构

```
app/
├── lib/
│   ├── main.dart                      # 应用入口
│   ├── config/
│   │   └── app_config.dart            # API / LiveKit 地址配置
│   ├── models/
│   │   ├── message_item.dart          # 消息模型
│   │   └── call_token.dart            # 通话 Token 模型
│   ├── services/
│   │   ├── api_service.dart           # 后端 API 封装
│   │   └── audio_service.dart         # 录音与播放
│   ├── pages/
│   │   ├── chat_page.dart             # 对话页 ⭐
│   │   └── voice_call_page.dart       # 语音通话页 ⭐
│   └── widgets/
│       ├── message_bubble.dart        # 消息气泡
│       ├── chat_input_bar.dart        # 底部输入栏
│       └── wave_animation.dart        # 通话波形动效
├── ios/                               # iOS 权限配置
├── android/                           # Android 权限配置
└── pubspec.yaml
```

### 3.1 架构关系

```mermaid
flowchart TB
    ChatPage[对话页] --> ApiService
    ChatPage --> AudioService
    VoiceCallPage[语音通话页] --> ApiService
    VoiceCallPage --> LiveKit[livekit_client]
    ApiService --> GoAPI[Go API :8000]
    LiveKit --> LKServer[LiveKit Server :7880]
```

---

## 4. 对话页（ChatPage）

### 4.1 功能清单

| 编号 | 功能 | 状态 |
|------|------|------|
| P1-01 | 消息流，用户右 / Agent 左 | ✅ |
| P1-02 | 多行文字输入框 | ✅ |
| P1-03 | 发送按钮，空内容不可发 | ✅ |
| P1-04 | 按住说话，松手发送，上滑取消 | ✅ |
| P1-05 | 语音气泡显示时长，点击播放 | ✅ |
| P1-06 | Agent 文字回复打字机效果 | ✅ |
| P1-07 | Agent 语音回复 | ⚪ 首期仅文字（后端未生成 TTS） |
| P1-08 | 语音通话入口 | ✅ |
| P1-09 | 错误 SnackBar 提示 | ✅ |
| P1-10 | 挂断后刷新消息流 | ✅ |

### 4.2 界面线框

```
┌────────────────────────────────────┐
│  AI 语音助手                    🔄  │
├────────────────────────────────────┤
│                                    │
│  🤖  [Agent 消息气泡]               │
│                                    │
│              [用户消息气泡]  👤     │
│                                    │
├────────────────────────────────────┤
│  ┌──────────────────────────────┐  │
│  │ 输入文字...                   │  │
│  └──────────────────────────────┘  │
│   🎤按住说话   📞语音通话     发送   │
└────────────────────────────────────┘
```

### 4.3 对接 API

| 用户操作 | 调用接口 |
|----------|----------|
| 进入页面 | `GET /api/messages` |
| 点击刷新 | `GET /api/messages` |
| 发送文字 | `POST /api/messages/text` |
| 按住说话松手 | `POST /api/messages/voice` |
| 播放语音 | `GET /api/files/voice/:file` |

---

## 5. 语音通话页（VoiceCallPage）

### 5.1 功能清单

| 编号 | 功能 | 状态 |
|------|------|------|
| P2-01 | 全屏呈现 | ✅ |
| P2-02 | 中央 Agent 头像 | ✅ |
| P2-03 | 状态：连接中 / 聆听 / 说话 | ✅ |
| P2-04 | 波形动效 | ✅ |
| P2-05 | 自动开启麦克风 | ✅ |
| P2-06 | Agent 实时语音 | ⚪ 需 LiveKit Agent |
| P2-07 | 红色挂断按钮 | ✅ |
| P2-08 | 通话时长 mm:ss | ✅ |
| P2-09 | 连接失败错误提示 | ✅ |
| P2-10 | 挂断释放连接 | ✅ |

### 5.2 界面线框

```
┌────────────────────────────────────┐
│  ✕                                 │
│                                    │
│            [ Agent 头像 ]           │
│                                    │
│            正在聆听...              │
│            ──∿∿∿∿──               │
│              01:23                 │
│                                    │
│            ( 挂断 )                │
└────────────────────────────────────┘
```

### 5.3 通话流程

```mermaid
sequenceDiagram
    participant Page as VoiceCallPage
    participant API as Go API
    participant LK as LiveKit Server

    Page->>API: POST /api/call/token
    API-->>Page: token, roomId, url
    Page->>LK: room.connect(url, token)
    Page->>LK: setMicrophoneEnabled(true)
    Note over Page: 显示状态与计时
    Page->>API: POST /api/call/end
    Page->>LK: disconnect
    Page-->>ChatPage: 返回并刷新消息
```

---

## 6. 网络地址配置

配置文件：`lib/config/app_config.dart`

| 环境 | API 地址 | 说明 |
|------|----------|------|
| iOS 模拟器 | `http://127.0.0.1:8000` | 默认 |
| Android 模拟器 | `http://10.0.2.2:8000` | 自动切换 |
| 真机 | 需手动指定 | 见下方命令 |

LiveKit WebSocket 地址会随平台自动将 `127.0.0.1` 替换为 `10.0.2.2`（Android 模拟器）。

**真机调试示例：**

```bash
flutter run \
  --dart-define=API_BASE_URL=http://192.168.1.100:8000 \
  --dart-define=LIVEKIT_URL=ws://192.168.1.100:7880
```

将 `192.168.1.100` 替换为你电脑的局域网 IP。

---

## 7. 权限配置

### iOS（`ios/Runner/Info.plist`）

- `NSMicrophoneUsageDescription` — 麦克风权限说明
- `NSAllowsLocalNetworking` — 允许访问本地 HTTP / WS

### Android（`android/app/src/main/AndroidManifest.xml`）

- `INTERNET`
- `RECORD_AUDIO`
- `MODIFY_AUDIO_SETTINGS`
- `android:usesCleartextTraffic="true"` — 开发环境 HTTP 明文

---

## 8. 启动方式

需同时运行三个服务：

**终端 1：LiveKit Server**

```bash
# 方式 A
livekit-server --dev

# 方式 B
docker compose up -d
```

**终端 2：Go API**

```bash
cd server
go mod tidy
make run
```

**终端 3：Flutter 客户端**

```bash
cd app
flutter pub get
flutter run
```

---

## 9. 与 PRD / 后端对照

| PRD 能力 | Flutter | 后端 | 备注 |
|----------|---------|------|------|
| 对话页 - 消息流 | ✅ | ✅ | |
| 对话页 - 文字 | ✅ | ✅ | 打字机效果在前端 |
| 对话页 - 语音 | ✅ | ✅ | Agent 回复仅文字 |
| 对话页 - 通话入口 | ✅ | ✅ | |
| 通话页 - 连接 | ✅ | ✅ | LiveKit Token |
| 通话页 - 挂断 | ✅ | ✅ | |
| 通话页 - Agent 语音 | ❌ | ❌ | 需 Agent 服务 |
| 登录 / 会话列表 | ❌ | ❌ | v1.1 |

---

## 10. 首期限制与后续计划

| 项目 | 首期 | 后续 |
|------|------|------|
| Agent 实时语音通话 | 仅连房间 + 开麦 | 部署 LiveKit Agent |
| 语音消息 Agent 回复 | 文字 | TTS 音频播放 |
| 流式文字 | 前端打字机模拟 | 后端 SSE |
| 登录鉴权 | 无 | v1.1 |
| 多会话 | 固定 `default-session` | v1.1 |

---

## 11. 相关文档

- [PRD-语音对话助手.md](./PRD-语音对话助手.md)
- [后端实现说明.md](./后端实现说明.md)
- [LIVEKIT-STACK.md](./LIVEKIT-STACK.md)
- [LiveKit Flutter SDK](https://docs.livekit.io/transport/sdk-platforms/flutter/)

---

## 修订记录

| 版本 | 日期 | 说明 |
|------|------|------|
| v1.0 | 2026-06-12 | 初版，对话页 + 语音通话页 |
