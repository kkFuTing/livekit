# 按住说话 STT 方案对比

| 项目 | 内容 |
|------|------|
| 文档版本 | v1.0 |
| 状态 | 方案说明，待决策 |
| 更新日期 | 2026-06-13 |
| 关联文档 | [PRD-语音对话助手.md](./PRD-语音对话助手.md)、[Agent实现方案.md](./Agent实现方案.md)、[STT-LLM-TTS选型说明.md](./STT-LLM-TTS选型说明.md)、[后端实现说明.md](../server/后端实现说明.md) |

---

## 1. 背景

### 1.1 当前实现状态

项目里已有两条语音相关链路，**完整程度不同**：

| 功能 | 入口 | 当前状态 |
|------|------|----------|
| **按住说话** | 对话页 → 长按录音 → 松手上传 | UI、录音、上传、存盘、播放 ✅；**STT 未做** ❌ |
| **语音通话** | 对话页 → 「语音通话」按钮 | LiveKit + Go 调度 + Python Agent ✅ |

### 1.2 按住说话缺什么

Flutter 录完音频后调用 `POST /api/messages/voice`，Go 后端 `message.go` 的 `Voice()` 目前：

1. 保存上传的音频文件
2. 用占位文案写入聊天记录（如「用户发送了一条 3 秒的语音消息」）
3. 把固定提示语交给 LLM，返回**文字**回复

**并未调用 ASR**，因此 AI 不知道用户实际说了什么。

### 1.3 待决策问题

要让「按住说话」真正听懂用户内容，常见有两种思路：

- **方案 A**：在 Go 后端接入百炼 ASR（STT）
- **方案 B**：改成走 Python Agent（LiveKit 实时链路）

本文对比两者差异，并给出推荐。

---

## 2. 架构总览：两条线本来就应该分开

项目设计（见 [Agent实现方案.md](./Agent实现方案.md)）：

```mermaid
flowchart LR
    subgraph 消息线["消息线（异步）"]
        A1[按住说话 / 发文字] --> B1[Go API]
        B1 --> C1[STT / LLM / TTS]
        C1 --> D1[聊天记录]
    end

    subgraph 通话线["通话线（实时）"]
        A2[语音通话] --> B2[Go 发 Token + 调度 Agent]
        B2 --> C2[LiveKit 房间]
        C2 --> D2[Python Agent]
        D2 --> E2[实时 STT→LLM→TTS]
    end
```

| 维度 | 消息线（按住说话） | 通话线（语音通话） |
|------|-------------------|-------------------|
| 交互形态 | 录完再发，像微信语音条 | 边说边听，像打电话 |
| 传输 | HTTP 上传文件 | WebRTC 实时音频流 |
| 后端 | Go API | Go + LiveKit + Python Agent |
| 是否需建房间 | 否 | 是 |
| Agent 是否在线 | 否 | 是 |

**结论前置**：两种 STT 接入方式服务的是**不同产品形态**，不是简单二选一。

---

## 3. 方案 A：Go 后端 + 百炼 ASR

### 3.1 流程

```mermaid
sequenceDiagram
    participant App as Flutter
    participant API as Go API
    participant ASR as 百炼 Paraformer
    participant LLM as 百炼 Qwen

    App->>App: 长按录音
    App->>API: POST /api/messages/voice（音频文件）
    API->>ASR: 语音识别
    ASR-->>API: 转写文本
    API->>LLM: 带上下文生成回复
    LLM-->>API: 回复文本
    API-->>App: userMessage + agentMessage
    App->>App: 展示在聊天列表
```

### 3.2 改动范围

| 层级 | 改动 |
|------|------|
| Flutter | 基本不用改（已上传 m4a） |
| Go API | 新增 STT 调用；`Voice()` 用真实转写替换占位文案 |
| Python Agent | 不动 |
| 配置 | `config.yaml` 复用现有 `llm.apiKey`，或单独加 `stt.*` 配置 |

### 3.3 优点

- **符合现有 UX**：按住 → 松手 → 等一条回复，消息进聊天记录
- **实现集中**：主要改 Go 一处，Flutter、Agent 无感
- **不依赖 LiveKit 房间**：Agent 挂了也不影响发语音消息
- **延迟可接受**：上传 + ASR + LLM，通常 1～3 秒，适合异步消息
- **历史可追溯**：用户语音、AI 回复自然落在同一会话里

### 3.4 缺点

- Go 需自行对接 DashScope ASR HTTP/WebSocket API
- 若还要 **AI 语音回复**（TTS），Go 需再调百炼 TTS，或返回音频 URL
- 与 Python Agent 的 STT/LLM/TTS 逻辑**部分重复**（同一百炼 Key，两套接入代码）

### 3.5 可选扩展

| 阶段 | 能力 | 说明 |
|------|------|------|
| 首期 | STT + LLM 文字回复 | 最小可用，与文字聊天一致 |
| 二期 | + TTS 语音回复 | Agent 消息类型为 voice，App 播放 `contentAudioUrl` |
| 三期 | 流式 LLM | 打字机效果（文字聊天已有类似逻辑） |

---

## 4. 方案 B：改成走 Python Agent

### 4.1 设想流程

若强行把「按住说话」接到 Agent：

```mermaid
sequenceDiagram
    participant App as Flutter
    participant API as Go API
    participant LK as LiveKit
    participant Agent as Python Agent

    App->>App: 长按录音
    App->>API: 请求 Token / 建房间
    API->>LK: 创建房间 + 调度 Agent
    App->>LK: 加入房间，推送音频
    Agent->>Agent: VAD→STT→LLM→TTS
    Agent->>LK: 播报音频
    LK->>App: 播放
    Note over App,Agent: 还需把结果同步回 Go 聊天记录
```

### 4.2 优点

- Agent 侧 **STT / LLM / TTS 已就绪**（`livekit-plugins-aliyun`）
- 天然支持实时、打断、语音播报
- 百炼能力已在 Agent 里验证

### 4.3 缺点

| 问题 | 说明 |
|------|------|
| **架构不匹配** | 按住说话是「录完再传」；Agent 为「实时流」设计 |
| **开销大** | 每条语音消息都要建房间、调度 Agent、WebRTC 建连 |
| **延迟高** | 建连 + 进房 + 调度，比 HTTP 上传慢，体验像「为发一条语音而打一次电话」 |
| **聊天记录难同步** | Agent 在 LiveKit 里说话，Go 消息列表需额外接口同步 |
| **Flutter 大改** | 不能继续 `MultipartRequest` 上传，要改成连房间或混合方案 |
| **与语音通话重复** | 两条入口最终都像实时通话，产品边界模糊 |

### 4.4 适用场景

「走 Agent」适合 **语音通话页**，不适合 **按住说话**。除非产品改为：**取消语音条，只保留实时通话**。

---

## 5. 对比表

| 维度 | 方案 A：Go + 百炼 STT | 方案 B：走 Agent |
|------|----------------------|------------------|
| 产品形态 | 聊天语音条 + 文字/可选语音回复 | 实时通话 |
| 改动量 | 小（主要 Go） | 大（Flutter + Go + Agent + 同步） |
| 运行时依赖 | Go + 百炼 API | Docker + LiveKit + Agent 常驻 |
| 单条消息延迟 | 低～中（1～3s 可接受） | 高（建连开销） |
| 历史消息 | 自然入库 | 需额外设计 |
| Agent 挂了 | 按住说话仍可用 | 不可用 |
| 与「语音通话」关系 | **互补** | **重叠** |
| 代码重复 | Go 单独接 ASR/LLM/TTS | 复用 Agent 能力但滥用架构 |

---

## 6. 推荐结论

| 功能 | 推荐方案 |
|------|----------|
| **按住说话** | **方案 A**：Go 后端接入百炼 ASR（Paraformer），再调现有 LLM；需要语音回复时加 TTS |
| **语音通话** | **保持现状**：Python Agent + LiveKit（已实现） |

一句话：

- **Go STT** = 补全「语音消息」异步聊天能力  
- **走 Agent** = 做「实时通话」，不应套在按住说话上  

这与 PRD 中「文字/语音消息 + 实时通话」的双轨设计一致。

---

## 7. 方案 A 落地参考（Go + 百炼）

### 7.1 涉及文件

```
server/
├── manifest/config/config.yaml    # 可选：stt.model、stt.enabled
├── internal/service/
│   ├── message.go                 # Voice() 中调用 STT
│   └── stt.go                     # 新增：百炼 ASR 封装
```

### 7.2 伪代码流程

```go
// message.go Voice() 中，保存音频后：

transcript, err := stt().Transcribe(ctx, savePath)
if err != nil {
    return nil, err
}

userMsg := s.store.appendMessage(sessionId,
    newMessage(sessionId, consts.RoleUser, consts.TypeVoice, transcript, audioUrl, req.DurationMs))

reply, err := llm().Reply(ctx, history, transcript)
// ... 后续与 Text() 类似
```

### 7.3 百炼 ASR 参考

| 项 | 值 |
|----|-----|
| 模型 | `paraformer-realtime-v2`（与 Agent 一致） |
| API Key | 与 `llm.apiKey` / `agent/.env` 中 `DASHSCOPE_API_KEY` 可共用 |
| 文档 | [阿里云百炼 - 语音识别](https://bailian.console.aliyun.com/) |
| 输入格式 | App 当前录 **m4a (AAC)**，需确认 ASR 接口是否支持，必要时 Go 或 Flutter 转 wav/pcm |

### 7.4 音频格式注意

Flutter `AudioService` 当前配置：

- 编码：`AudioEncoder.aacLc`
- 扩展名：`.m4a`

接入 ASR 前需确认百炼该模型对 **m4a** 的支持；若不支持，可选：

1. Flutter 改为录 wav / pcm  
2. Go 上传后转码再送 ASR  

---

## 8. 与 PRD 首期目标的对应

PRD 首期要求：

- 按住发送语音消息，Agent **语音 + 文字**回复  
- 语音通话，Agent 实时语音回复  

| PRD 能力 | 当前 | 方案 A 后 |
|----------|------|-----------|
| 按住说话 → 听懂内容 | ❌ | ✅（STT） |
| 按住说话 → 文字回复 | ⚠️ 占位 | ✅（LLM） |
| 按住说话 → 语音回复 | ❌ | 需再加 TTS |
| 语音通话 → 实时对话 | ✅ | 不变（Agent） |

---

## 9. 决策 checklist

实施前确认：

- [ ] 按住说话首期是否只要 **文字回复**，还是必须 **语音回复**？
- [ ] 百炼 ASR 是否接受 m4a，还是要改录音格式？
- [ ] `llm.apiKey` 是否与 STT 共用同一 DashScope Key？
- [ ] 语音通话继续独立走 Agent，不与按住说话合并？

---

## 10. 相关代码索引

| 说明 | 路径 |
|------|------|
| 按住说话 UI | `app/lib/widgets/chat_input_bar.dart` |
| 录音与上传 | `app/lib/pages/chat_page.dart`、`app/lib/services/audio_service.dart` |
| 语音消息 API | `app/lib/services/api_service.dart` → `POST /api/messages/voice` |
| 后端占位逻辑 | `server/internal/service/message.go` → `Voice()` |
| 文字 LLM | `server/internal/service/llm.go` |
| 实时通话 Agent | `agent/agent.py` |
| 通话调度 | `server/internal/service/call.go` |
