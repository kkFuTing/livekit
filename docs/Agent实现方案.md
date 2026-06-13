# Agent 实现方案

| 项目 | 内容 |
|------|------|
| 文档版本 | v1.0 |
| 状态 | 已实现（GLM + 百炼 DashScope） |
| 更新日期 | 2026-06-13 |
| 建议语言 | **Python** |
| 关联文档 | [PRD-语音对话助手.md](./PRD-语音对话助手.md)、[LIVEKIT-STACK.md](./LIVEKIT-STACK.md)、[后端实现说明.md](./后端实现说明.md) |

---

## 1. 语言选型：Python（不用 Go）

| | Python | Go |
|---|--------|-----|
| LiveKit Agents 官方框架 | ✅ 成熟 | ❌ 无官方 Agents 框架 |
| STT / LLM / TTS 插件 | 丰富（OpenAI、Deepgram、Cartesia 等） | 需自己拼，成本高 |
| 语音对话示例 / 文档 | 最多 | 几乎没有 |
| 与现有 Go 后端 | **独立进程**，语言不必一致 | 语言统一，但实现难度大很多 |

**结论：用 Python。**

**原因：** LiveKit 的实时语音 Agent 生态主要在 Python（和 TypeScript）上，Go 不适合做这块。Agent 是独立服务，和 Go API 通过 LiveKit 房间协作，不冲突。

**技术栈建议：**

```
livekit-agents + OpenAI（或兼容 API）
  ├── VAD（语音活动检测）
  ├── STT（语音转文字）
  ├── LLM（生成回复）
  └── TTS（文字转语音）
```

首期可全部使用 OpenAI，减少供应商数量；后续可替换为 Deepgram、阿里等。

---

## 2. 整体思路

```mermaid
sequenceDiagram
    participant App as Flutter
    participant API as Go API
    participant LK as LiveKit Server
    participant Agent as Python Agent

    App->>API: POST /call/token
    API->>LK: 创建房间 + 调度 Agent
    API-->>App: token + roomId
    App->>LK: 加入房间，开麦
    Agent->>LK: 加入同一房间
    loop 实时对话
        App->>LK: 用户音频
        LK->>Agent: 转发
        Agent->>Agent: VAD→STT→LLM→TTS
        Agent->>LK: Agent 音频
        LK->>App: 播放
    end
    App->>API: POST /call/end
```

**核心原则：**

1. **Agent 是独立进程**，常驻运行，监听 LiveKit 的 Agent 任务。
2. **用户发起通话时**，Go API 在签发 Token 的同时 **调度 Agent 进入房间**（否则房间里只有用户，没有 AI）。
3. **Flutter 基本不用改**——已能连房间、开麦、播放远端音频；Agent 进房后会自动说话。
4. **文字 / 语音消息**仍走 Go API + LLM（现有逻辑）；**实时通话**走 Python Agent，两条线分开，符合 PRD。

---

## 3. 计划改动的位置

### 3.1 新增 `agent/`（主要工作）

```
agent/
├── requirements.txt      # 或 pyproject.toml
├── .env.example          # API Key 模板
└── agent.py              # Agent 入口（VoicePipeline）
```

**实现内容：**

- 连接 LiveKit（`LIVEKIT_URL`、`API_KEY`、`API_SECRET`）
- 定义 Voice Agent（人设 Prompt、中文回复）
- 接入 STT / LLM / TTS
- 支持用户打断（Barge-in，LiveKit Agents 内置能力）

### 3.2 改动 Go 后端 `server/`（小改）

| 文件 | 改动 |
|------|------|
| `manifest/config/config.yaml` | 增加 `agent` 配置（是否启用调度、agent 名称等） |
| `internal/service/livekit.go` | 增加 **Agent Dispatch**（创建通话时把 Agent 派进房间） |
| `internal/service/call.go` | `Token()` 里在签发 Token 后触发调度 |

**不改动：** 消息相关接口、Flutter 客户端、现有 API 路径。

### 3.3 改动 `docker-compose.yml`（可选）

- 增加 `agent` 服务，与 `livekit` 一起 `docker compose up`
- 首期也可先本机 `python agent.py dev`，不强制 Docker

### 3.4 文档更新（开发完成后）

| 文档 | 更新内容 |
|------|----------|
| `后端实现说明.md` | 补充 Agent 调度说明 |
| `Flutter客户端实现说明.md` | 标注通话 Agent 语音已实现 |
| `LIVEKIT-STACK.md` | 可选补充 Agent 章节 |

### 3.5 基本不动

| 模块 | 原因 |
|------|------|
| Flutter `app/` | 已能连房间、播远端音频 |
| 对话页文字/语音消息 | 仍走 Go API，不经过 Agent |

---

## 4. 配置与环境变量（预览）

### Agent（`agent/.env`）

```env
LIVEKIT_URL=ws://127.0.0.1:7880
LIVEKIT_API_KEY=devkey
LIVEKIT_API_SECRET=secret
OPENAI_API_KEY=sk-...
```

### Go API（`config.yaml` 新增）

```yaml
agent:
  enabled: true
  agentName: "voice-assistant"   # 与 Python 里注册的名称一致
```

### 前置条件

需准备 **OpenAI API Key**（或兼容 OpenAI 格式的 Key + Base URL）。

---

## 5. 首期 Agent 范围

### 做

- 实时语音通话：听 → 想 → 说
- 中文对话、可配置人设 Prompt
- 用户说话时可打断 Agent（Barge-in）
- 与现有 `/call/token`、`/call/end` 流程打通

### 不做（后续版本）

- 工具调用（查天气等）
- 通话内容同步到消息流（可做，首期非必须）
- 替换 Go API 里文字/语音消息的 LLM

---

## 6. 本地启动顺序（开发完成后）

```bash
# 1. LiveKit
livekit-server --dev

# 2. Python Agent
cd agent && pip install -r requirements.txt && python agent.py dev

# 3. Go API
cd server && make run

# 4. Flutter
cd app && flutter run
```

---

## 7. 待拍板事项

| # | 问题 | 建议 |
|---|------|------|
| 1 | LLM/STT/TTS 供应商 | 首期统一 **OpenAI**（实现最快） |
| 2 | 部署方式 | 先本机 `python agent.py dev`，或一并写入 docker-compose |

---

## 8. 与 PRD 对照

| PRD 能力 | 当前 | Agent 完成后 |
|----------|------|--------------|
| 语音通话 - Agent 语音回复 | ❌ | ✅ |
| 语音通话 - 打断 | ❌ v1.1 | ✅（Agents 内置） |
| 对话页 - 文字/语音消息 | ✅ Go API | ✅ 不变 |
| 通话状态（聆听/说话） | ⚪ 仅连接状态 | ✅ 有 Agent 音频轨道 |

---

## 修订记录

| 版本 | 日期 | 说明 |
|------|------|------|
| v1.0 | 2026-06-12 | 初稿，待用户确认后开始开发 |
