# LiveKit 技术栈规划

本文档说明搭建 LiveKit 实时音视频服务时的语言选型、整体架构与分阶段落地路径，并预留后续接入 LiveKit Agent 的扩展方式。

---

## 整体架构

```mermaid
flowchart TB
    subgraph client [客户端]
        Web[Web 前端 TypeScript/React]
        Mobile[可选: iOS Swift / Android Kotlin]
    end

    subgraph control [控制面后端]
        API[API 服务 TypeScript 或 Go]
    end

    subgraph livekit [LiveKit 基础设施]
        LK[LiveKit Server 官方镜像/二进制]
        Agent[LiveKit Agent Python 或 TypeScript]
    end

    subgraph ai [AI 能力 后续接入]
        LLM[大模型 API]
        STT[语音识别]
        TTS[语音合成]
    end

    Web -->|1. 请求加入房间| API
    API -->|2. 签发 Token| Web
    Web -->|3. WebRTC 连接| LK
    API -->|房间管理| LK
    Agent -->|作为参与者加入房间| LK
    Agent --> LLM
    Agent --> STT
    Agent --> TTS
```

**核心原则：** LiveKit Server（SFU）本身无需用业务语言重写，通过 Docker 或官方二进制部署即可。需要选型的是三块：**控制面 API**、**客户端**、**Agent（可选）**。

---

## 各层语言分工

| 层级 | 语言/技术 | 职责 |
|------|-----------|------|
| LiveKit Server | 无（Docker / 二进制 + YAML） | SFU、房间调度、媒体转发 |
| 控制面 API | **TypeScript (Node.js)** 或 **Go** | 签发 JWT Token、用户/房间业务逻辑 |
| Web 客户端 | **TypeScript (React/Vue)** | 音视频 UI，使用 `livekit-client` |
| Agent | **Python** 或 **TypeScript** | 语音对话、AI 推理、工具调用 |
| C++（可选，后期） | LiveKit C++ SDK | 机器人、原生设备、高性能媒体管线 |

---

## 控制面 API：TypeScript vs Go

| | TypeScript | Go |
|---|------------|-----|
| 优势 | 与前端同语言，类型可共享，上手快 | 性能好、部署简单，与 LiveKit 服务端同源 |
| 适合 | 全栈或小团队快速迭代 | 偏后端、长期生产环境 |
| Server SDK | `livekit-server-sdk` (Node) | `server-sdk-go` |

**建议：** 若尚未确定团队技术栈，优先选 **TypeScript**，前后端统一，后续加 Agent 也更顺手。

---

## 为什么不建议用 C++ 做控制面后端

LiveKit 的「后端」有两种含义，需区分：

| 类型 | 做什么 | C++ 是否合适 |
|------|--------|--------------|
| **控制面后端** | 签发 Token、创建/销毁房间、调用 Server API | 不推荐 |
| **媒体面参与者** | 以 C++ 程序身份加入房间，推流/拉流/处理音视频 | 适合 |

官方 **Server API SDK** 支持：Go、Node.js、Python、Ruby、Java/Kotlin、PHP，**不包含 C++**。

C++ SDK 定位是**客户端 / 原生参与者**（桌面、机器人、嵌入式等），不能替代 Token 服务与房间管理。若坚持用 C++ 做控制面，需自行调用 REST/gRPC 并实现 JWT 签发，开发与维护成本高。

**C++ 的合理位置：** 后期若有机器人、工控、原生推流等需求，由 C++ 程序向 API 申请 Token 后作为特殊参与者接入房间，与 Web 客户端、Agent 共存。

---

## Agent 选型

| | Python | TypeScript |
|---|--------|------------|
| AI 生态 | 最丰富（模型、语音、工具链） | 够用，与全栈统一 |
| LiveKit Agents | 官方支持完善 | 官方同样支持 |
| 学习资料 | AI 方向示例多 | 与 API/前端代码风格一致 |

- **偏 AI 语音助手、客服、数字人** → 推荐 **Python Agent**
- **偏全栈统一、减少语言切换** → 推荐 **TypeScript Agent**

Agent 建议作为**独立进程/服务**部署，通过 Server API 或自有 API 获取 Token 后加入房间。

---

## 推荐方案

### 方案 A：全栈 TypeScript（推荐个人/小团队）

```
LiveKit Server   → Docker 部署
API 服务         → Node.js + TypeScript
Web 前端         → React + TypeScript
Agent（后续）    → TypeScript (livekit-agents)
```

- 主链路几乎只需掌握 **TypeScript**
- 适合：Web 会议、直播、AI 语音对话
- C++ 可并行学习，不阻塞主项目

### 方案 B：Go 后端 + Python Agent（偏生产与 AI）

```
LiveKit Server   → Docker 部署
API 服务         → Go
Web 前端         → React + TypeScript
Agent（后续）    → Python (livekit-agents)
```

- 控制面稳定，Agent 侧 AI 生态最好
- 适合：长期生产、AI 能力较重的场景

---

## 分阶段落地

### 阶段 1：最小可用（不含 Agent）

1. Docker 启动 LiveKit Server
2. API 提供 `POST /token`，返回 JWT
3. React 页面：请求 Token → 连接房间 → 开麦/摄像头

**语言：** TypeScript（API + 前端），或 Go API + TypeScript 前端。

### 阶段 2：业务后端

在 API 中扩展：用户登录、房间创建与列表、发布/订阅权限等。仍使用同一套 TS 或 Go，无需引入 C++。

### 阶段 3：接入 Agent

```
用户浏览器 ←→ LiveKit Server ←→ Agent 进程
                      ↑
                 API（为浏览器与 Agent 签发 Token）
```

1. 独立部署 Python 或 TypeScript Agent 进程
2. Agent 获取 Token 后以参与者身份加入房间
3. 接入 STT → LLM → TTS，实现语音对话

控制面 API **无需更换语言**，仅增加 Agent 服务部署。

### 阶段 4（可选）：C++ 参与者

机器人或工控设备通过 C++ SDK 连接：向 API 申请 Token → `connect` 进房间，与 Web 端、Agent 同房间协作。

---

## 推荐目录结构（方案 A）

```
livekit/
├── docker-compose.yml      # livekit-server、redis（按需）
├── api/                    # Node.js + TypeScript
│   └── src/
│       ├── token.ts        # Token 签发
│       └── rooms.ts        # 房间管理
├── web/                    # React + TypeScript
│   └── src/
│       └── Room.tsx        # 房间页面
└── agent/                  # 阶段 3 新增
    └── agent.ts            # 或 agent/main.py（方案 B）
```

---

## 快速对照表

| 组件 | 推荐语言 |
|------|----------|
| LiveKit Server | 不写业务代码，Docker 部署 |
| 控制面 API | TypeScript（或 Go） |
| Web 客户端 | TypeScript |
| Agent | Python（AI 重）或 TypeScript（全栈统一） |
| C++ | 暂不接入主链路；后期设备/机器人端 |

**一句话：** TypeScript 负责 API 与前端；Agent 用 Python 或 TypeScript；C++ 留作后期原生/机器人扩展。

---

## 参考链接

- [LiveKit 文档](https://docs.livekit.io/)
- [自托管部署](https://docs.livekit.io/transport/self-hosting/)
- [Server API SDK](https://docs.livekit.io/reference/server/server-apis/)
- [Agents 框架](https://docs.livekit.io/agents/)
- [C++ SDK](https://docs.livekit.io/transport/sdk-platforms/cpp/)
