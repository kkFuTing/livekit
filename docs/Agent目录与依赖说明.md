# Agent 目录与依赖说明

| 项目 | 内容 |
|------|------|
| 文档版本 | v1.0 |
| 状态 | 已实现（百炼 DashScope + LiveKit Agents） |
| 更新日期 | 2026-06-13 |
| 关联文档 | [Agent实现方案.md](./Agent实现方案.md)、[部署与启动说明.md](./部署与启动说明.md)、[按住说话STT方案对比.md](./按住说话STT方案对比.md) |

---

## 1. 为什么 `agent/` 里代码很少？

这是 **正常现象**，不是漏写。

LiveKit 的 Python Agent 采用「**薄入口 + 框架 + 插件**」模式：

- **实时语音管线**（VAD → STT → LLM → TTS → 推流）由 pip 包实现
- **本项目**只写：用哪家 AI、什么模型、什么人设、怎么启动 Worker

因此 `agent/agent.py` 大约 40 行即可跑通语音通话，复杂逻辑在依赖库里，不在 Git 仓库里。

---

## 2. 目录结构

```
agent/
├── agent.py              # 你写的：入口、组装 STT/LLM/TTS、注册 Worker
├── requirements.txt      # 你写的：要安装哪些 pip 包
├── .env.example          # 你写的：配置模板（可提交 git）
├── .env                  # 你填的：Key 与模型（git 忽略，本地才有）
├── .venv/                # 本地虚拟环境（git 忽略，pip 包装在这里）
└── __pycache__/          # Python 缓存（可忽略）
```

IDE 文件树可能看不到 `.env`、`.venv`（被 `.gitignore` 忽略），但磁盘上存在。

---

## 3. 哪些是你写的，哪些是 pip 包？

### 3.1 你（本项目）写的

| 文件 | 作用 |
|------|------|
| `agent.py` | 连接 LiveKit；被调度进房间后创建 `AgentSession`；配置百炼 STT/LLM/TTS |
| `requirements.txt` | 锁定依赖版本 |
| `.env` / `.env.example` | API Key、模型名、Agent 名称、人设 |

### 3.2 pip 包（第三方，不是你写的）

安装命令：`pip install -r requirements.txt`（需在 `.venv` 虚拟环境中执行）。

| 包名 | 来源 | 作用 |
|------|------|------|
| `livekit-agents` | LiveKit 官方 | Agent 框架：Worker 注册、收任务、进房间、会话生命周期 |
| `livekit-plugins-aliyun` | 社区插件 | 封装阿里云百炼 STT / LLM / TTS |
| `livekit-plugins-silero` | LiveKit 插件 | VAD（判断用户何时在说话） |
| `python-dotenv` | 第三方 | 读取 `.env` |
| `httpx`、`openai` 等 | 第三方 | 插件内部调用 HTTP API 的依赖 |

**类比：**

- pip 包 = 引擎和零件（别人造好）
- `agent.py` = 组装说明书（你写：接哪几个零件、用什么油、什么设定）

实际代码在 `.venv/lib/python3.x/site-packages/` 下，体量很大，**不需要也不应该拷进项目仓库**。

---

## 4. `agent.py` 在做什么？

```mermaid
sequenceDiagram
    participant LK as LiveKit Server
    participant Worker as agent.py (Worker)
    participant Plugin as pip 插件 (aliyun/silero)
    participant API as 百炼 DashScope

    Worker->>LK: 启动 dev，注册 agent_name=voice-assistant
    Note over LK: 用户点「语音通话」
    participant Go as Go API
    Go->>LK: CreateAgentDispatch(room, voice-assistant)
    LK->>Worker: 下发 Job
    Worker->>LK: 以 Agent 身份加入房间
    loop 实时对话
        Worker->>Plugin: 音频流
        Plugin->>API: STT / LLM / TTS
        Plugin->>LK: Agent 语音轨
    end
```

核心代码逻辑（简化）：

1. `load_dotenv(".env")` — 加载配置  
2. `WorkerOptions(agent_name=...)` — 向 LiveKit 注册，名称须与 Go `config.yaml` 里 `agent.agentName` 一致  
3. `AgentSession(vad, stt, llm, tts)` — 把 silero + 百炼插件拼成一条管线  
4. `session.start` + `generate_reply` — 进房并开始对话  

**没有**在 `agent.py` 里手写 HTTP 调百炼；那是 `livekit-plugins-aliyun` 的事。

---

## 5. 和 Go 后端的分工

| 能力 | 负责方 | 路径 |
|------|--------|------|
| 文字聊天 | Go API + 百炼 LLM | `server/internal/service/llm.go` |
| 语音通话 Token | Go API | `server/internal/service/call.go` |
| **调度 Agent 进房间** | Go API | `call.go` → `DispatchAgent()` |
| 实时 STT / LLM / TTS | Python Agent | `agent/agent.py` + pip 插件 |
| 音频转发 | LiveKit Server | `docker compose` |

两条线：

- **消息线**（发文字、按住说话上传文件）→ Go  
- **通话线**（语音通话按钮）→ Go 发 Token + 调度 → Python Agent  

详见 [按住说话STT方案对比.md](./按住说话STT方案对比.md)。

---

## 6. 配置对应关系

| 配置项 | Python `agent/.env` | Go `server/manifest/config/config.yaml` |
|--------|---------------------|----------------------------------------|
| 百炼 Key | `DASHSCOPE_API_KEY` | `llm.apiKey`（文字聊天用，可与 Agent 共用） |
| LiveKit | `LIVEKIT_URL` / `KEY` / `SECRET` | `livekit.*` |
| Agent 名称 | `AGENT_NAME=voice-assistant` | `agent.agentName: voice-assistant` |
| 是否调度 Agent | — | `agent.enabled: true` |
| LLM 模型 | `ALIYUN_LLM_MODEL` | `llm.model` |
| STT / TTS | `ALIYUN_STT_MODEL` / `ALIYUN_TTS_MODEL` | —（仅 Agent 用） |

**Agent 名称三处必须一致：** `.env` 的 `AGENT_NAME`、Go 的 `agent.agentName`、调度时传入的 name。

---

## 7. 本地启动（Agent 部分）

```bash
cd agent
python3 -m venv .venv          # 首次
source .venv/bin/activate
pip install -r requirements.txt
cp .env.example .env           # 填 DASHSCOPE_API_KEY
.venv/bin/python agent.py dev
```

成功标志：终端出现 `registered worker`，且 `agent_name` 为 `voice-assistant`。

完整四端启动顺序见 [部署与启动说明.md](./部署与启动说明.md)。

---

## 8. 以后要在 `agent/` 加什么代码？

当前首期只有实时通话，一个 `agent.py` 足够。后续常见扩展：

| 需求 | 可能新增 |
|------|----------|
| 复杂人设 / 多段 prompt | `prompts.py` 或拆函数 |
| Agent 调外部工具（查天气、查库） | `tools/` + LiveKit function calling |
| 通话结束同步摘要到 Go | Agent 内 HTTP 调 Go API，或 Go 侧 webhook |
| 换 STT/LLM/TTS 供应商 | 改 `requirements.txt` 和 `agent.py` 里的 plugin 引用 |

**不需要**把 pip 包源码拷进仓库；换能力时换插件或改 `agent.py` 组装方式即可。

---

## 9. 常见问题

### Q: `agent/` 只有几个文件，是不是没实现？

不是。语音通话能通、Agent 能进房说话，就说明已实现；实现主要在 pip 插件 + 薄入口。

### Q: pip 包是我写的吗？

不是。LiveKit、阿里云插件、httpx 等均为第三方开源/商业 SDK，通过 `requirements.txt` 安装。

### Q: `.venv` 要提交 git 吗？

不要。每人本地 `python3 -m venv .venv && pip install -r requirements.txt` 即可。

### Q: Agent 和 Go 文字 LLM 重复吗？

职责不同：Go 管 HTTP 消息；Agent 管 LiveKit 房间里的实时音频管线。百炼 Key 可以共用，代码路径分开。

---

## 10. 相关代码索引

| 说明 | 路径 |
|------|------|
| Agent 入口 | `agent/agent.py` |
| 依赖清单 | `agent/requirements.txt` |
| 环境变量模板 | `agent/.env.example` |
| Go 调度 Agent | `server/internal/service/call.go` |
| Go LiveKit 封装 | `server/internal/service/livekit.go` |
| Flutter 通话页 | `app/lib/pages/voice_call_page.dart` |
| 实现方案（选型） | [Agent实现方案.md](./Agent实现方案.md) |
