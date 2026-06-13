# GoFrame 接口实现流程说明（初学者复习）

| 项目 | 内容 |
|------|------|
| 文档版本 | v1.0 |
| 更新日期 | 2026-06-13 |
| 适用读者 | 第一次接触 Go / GoFrame 的开发者 |
| 示例接口 | `POST /api/messages/text`（发送文字消息） |
| 相关文档 | [后端实现说明.md](./后端实现说明.md) |

---

## 1. 先说结论：代码在哪？

以 **`POST /api/messages/text`** 为例，按调用顺序对应文件：

| 顺序 | 层级 | 文件 | 关键符号 |
|------|------|------|----------|
| 1 | 程序入口 | `main.go` | `cmd.Main.Run()` |
| 2 | 路由注册 | `internal/cmd/cmd.go` | `s.Group("/api")` + `group.Bind(message.NewV1())` |
| 3 | 路由定义 | `api/message/v1/message.go` | `TextReq` 的 `g.Meta` 标签 |
| 4 | 接口约定 | `api/message/message.go` | `IMessageV1` 接口 |
| 5 | Controller | `internal/controller/message/message_v1_message.go` | `Text()` 方法 |
| 6 | Service | `internal/service/message.go` | `Text()` 业务逻辑 |
| 7 | 存储 | `internal/service/store.go` | `appendMessage()` |
| 8 | LLM | `internal/service/llm.go` | `Reply()` |

**为什么不好找？**

- 没有 `routes.go` 或 `router.POST(...)` 这种传统写法
- 路由路径写在 **struct 标签**里（`g.Meta`）
- Handler 方法名是 **`Text`**，不是 `MessagesText` 或 `HandleTextMessage`

---

## 2. Go 项目从哪里跑起来？

### 2.1 `main.go` — 程序入口

Go 程序从 `main` 包里的 `main()` 函数开始：

```go
// server/main.go
func main() {
    cmd.Main.Run(gctx.GetInitCtx())
}
```

含义：启动 `internal/cmd` 里定义的命令，最终跑 HTTP 服务。

### 2.2 `make run` 实际执行什么？

```makefile
# server/hack/hack.mk
run:
    cd $(SERVER_DIR) && go run main.go
```

等价于在 `server/` 目录执行：

```bash
go run main.go
```

---

## 3. GoFrame 分层架构（本项目）

```
HTTP 请求
    ↓
internal/cmd          ← 注册路由、中间件
    ↓
internal/controller   ← 薄控制器，几乎只转调 service
    ↓
internal/service      ← 真正的业务逻辑
    ↓
store / llm / livekit ← 存储、大模型、LiveKit 等能力
```

| 目录 | 职责 | 能否写业务逻辑 |
|------|------|----------------|
| `api/` | 定义请求/响应结构体、路由 Meta、校验规则 | ❌ 只定义数据结构 |
| `internal/controller/` | 接收 HTTP，转调 service | ❌ 保持薄薄一层 |
| `internal/service/` | 业务实现 | ✅ 主要写在这里 |
| `internal/model/` | 内部领域模型 | 数据结构 |
| `manifest/config/` | YAML 配置 | 配置项 |

---

## 4. 路由是怎么注册的？

### 4.1 在 `cmd.go` 里挂路由组

```go
// server/internal/cmd/cmd.go
s := g.Server()
s.Group("/api", func(group *ghttp.RouterGroup) {
    group.Middleware(ghttp.MiddlewareHandlerResponse)  // 统一 JSON 响应格式
    group.Middleware(middlewareCORS)                   // 跨域
    group.Bind(
        call.NewV1(),
        message.NewV1(),
    )
})
s.Run()
```

要点：

1. **`Group("/api")`**：所有 Bind 进来的接口，前缀都是 `/api`
2. **`group.Bind(message.NewV1())`**：GoFrame 扫描 Controller 方法，自动注册路由
3. **没有**手写 `POST("/messages/text", handler)` 这种代码

### 4.2 在 `api/` 里用 `g.Meta` 定义路径和方法

```go
// server/api/message/v1/message.go
type TextReq struct {
    g.Meta    `path:"/messages/text" method:"post" tags:"Message" summary:"发送文字消息"`
    SessionId string `json:"sessionId" dc:"会话 ID，可选"`
    Content   string `json:"content" v:"required|min-length:1#消息内容不能为空"`
}

type TextRes struct {
    UserMessage  MessageItem `json:"userMessage"`
    AgentMessage MessageItem `json:"agentMessage"`
}
```

**最终 URL = Group 前缀 + Meta path：**

```
/api  +  /messages/text  →  POST /api/messages/text
```

文档里写的 `/messages/text` 是**相对路径**，完整路径要带 `/api`。

### 4.3 GoFrame 自动绑定规则（命名约定）

| 组件 | 命名规则 | 本例 |
|------|----------|------|
| 请求结构体 | `XxxReq` | `TextReq` |
| 响应结构体 | `XxxRes` | `TextRes` |
| Controller 方法 | 与 Req 前缀同名 | `Text(ctx, *TextReq) (*TextRes, error)` |

所以搜代码时搜 **`Text`** 和 **`TextReq`**，不要搜 `messages/text` 的 handler 函数名。

---

## 5. 完整请求流程（POST /api/messages/text）

### 5.1 时序图

```mermaid
sequenceDiagram
    participant Client as Flutter / curl
    participant GF as GoFrame HTTP
    participant Ctrl as ControllerV1
    participant Svc as service.Message
    participant Store as messageStore
    participant LLM as service.llm

    Client->>GF: POST /api/messages/text<br/>{"sessionId","content"}
    GF->>GF: 解析 JSON → TextReq<br/>校验 v 标签
    GF->>Ctrl: Text(ctx, req)
    Ctrl->>Svc: service.Message().Text(ctx, req)
    Svc->>Store: appendMessage(用户消息)
    Svc->>Store: recentChatHistory(最近20条)
    Svc->>LLM: Reply(历史, content)
    LLM-->>Svc: 回复文本
    Svc->>Store: appendMessage(agent消息)
    Svc-->>Ctrl: *TextRes
    Ctrl-->>GF: *TextRes
    GF->>GF: MiddlewareHandlerResponse 包装
    GF-->>Client: {"code":0,"data":{...}}
```

### 5.2 逐步对照代码

#### ① Flutter 发请求

```dart
// app/lib/services/api_service.dart
POST http://<服务器IP>:8000/api/messages/text
Body: {"sessionId": "default-session", "content": "你好"}
```

#### ② Controller 接收（只转发）

```go
// server/internal/controller/message/message_v1_message.go
func (c *ControllerV1) Text(ctx context.Context, req *v1.TextReq) (res *v1.TextRes, err error) {
    return service.Message().Text(ctx, req)
}
```

Controller 创建：

```go
// server/internal/controller/message/message_new.go
func NewV1() message.IMessageV1 {
    return &ControllerV1{}
}
```

#### ③ Service 执行业务

```go
// server/internal/service/message.go — Text() 方法
func (s *sMessage) Text(ctx context.Context, req *v1.TextReq) (res *v1.TextRes, err error) {
    // 1. 确定 sessionId（空则用 config 默认值）
    // 2. 校验 content 非空
    // 3. 保存用户消息到内存 store
    // 4. 取最近 20 条对话历史
    // 5. 调用 LLM 生成回复
    // 6. 保存 agent 消息
    // 7. 返回 userMessage + agentMessage
}
```

#### ④ 消息存内存

```go
// server/internal/service/store.go
func (s *messageStore) appendMessage(sessionId string, msg model.Message) model.Message
func (s *messageStore) recentChatHistory(sessionId string, limit int) []chatMessage
```

首期**没有数据库**，消息存在进程内存里，**重启服务后消息丢失**。

#### ⑤ LLM 回复

```go
// server/internal/service/llm.go
func (s *sLLM) Reply(ctx context.Context, history []chatMessage, userText string) (string, error)
```

当前配置（`manifest/config/config.yaml`）：

```yaml
llm:
  enabled: false   # 演示模式，不调外部 API
  apiKey: ""
```

`enabled: false` 时返回固定演示文案：`收到：xxx。（当前为演示模式...）`

#### ⑥ 统一响应格式

中间件 `ghttp.MiddlewareHandlerResponse` 把返回值包装成：

```json
{
  "code": 0,
  "message": "",
  "data": {
    "userMessage": { "id", "role", "type", "contentText", "createdAt" },
    "agentMessage": { ... }
  }
}
```

失败时 `code != 0`，`message` 为错误说明。

---

## 6. 其他接口对照表（同样套路）

| 完整路径 | Req 结构体 | Controller 方法 | Service 方法 |
|----------|------------|-----------------|--------------|
| `GET /api/messages` | `ListReq` | `List()` | `Message().List()` |
| `POST /api/messages/text` | `TextReq` | `Text()` | `Message().Text()` |
| `POST /api/messages/voice` | `VoiceReq` | `Voice()` | `Message().Voice()` |
| `POST /api/call/token` | `TokenReq` | `Token()` | `Call().Token()` |
| `POST /api/call/end` | `EndReq` | `End()` | `Call().End()` |

路由定义文件：

- 消息类：`api/message/v1/message.go`
- 通话类：`api/call/v1/call.go`

Controller：

- `internal/controller/message/message_v1_message.go`
- `internal/controller/call/call_v1_call.go`

Service：

- `internal/service/message.go`
- `internal/service/call.go`
- `internal/service/livekit.go`
- `internal/service/llm.go`

**例外：** `GET /api/files/voice/:file` 没有用 Bind，是在 `cmd.go` 里手写注册的：

```go
group.GET("/files/voice/:file", serveVoiceFile)
```

---

## 7. 常用 Go 语法速查（读本项目够用）

| 语法 | 示例 | 含义 |
|------|------|------|
| `package xxx` | `package service` | 当前文件属于哪个包 |
| `import (...)` | 导入依赖 | 类似其他语言的 import |
| `func Name()` | `func Message()` | 函数 |
| `(s *sMessage) Text()` | 方法 | `sMessage` 类型的方法，类似 class method |
| `*Type` | `*v1.TextReq` | 指针，可修改原对象 |
| `ctx context.Context` | 第一个参数 | 上下文，超时/取消/传值 |
| `(res *TextRes, err error)` | 双返回值 | Go 习惯返回结果 + 错误 |
| `` `json:"content"` `` | struct tag | 元数据：JSON 字段名、校验、路由 |
| `:=` | `content := "..."` | 短变量声明 |
| `if err != nil` | 错误处理 | Go 标准错误处理方式 |

**Service 单例写法：**

```go
var messageService = &sMessage{store: defaultMessageStore}

func Message() IMessage {
    return messageService
}
```

其他地方通过 `service.Message().Text(...)` 调用，类似单例。

---

## 8. 如何自己追踪一个接口？

以任意 API 为例，按下面步骤搜：

```bash
cd server

# 1. 搜路径（在 api 层找到 Req 定义）
rg "messages/text" api/

# 2. 搜 Controller 方法（TextReq → Text）
rg "func \(c \*ControllerV1\) Text" internal/controller/

# 3. 搜 Service 业务逻辑
rg "func \(s \*sMessage\) Text" internal/service/
```

或在 IDE 中：

1. 打开 `api/message/v1/message.go`，找到 `TextReq`
2. 跳转到 `ControllerV1.Text`
3. 跳转到 `service.Message().Text`

---

## 9. 本地手动测试

确保 `make run` 已启动，然后：

```bash
curl -X POST http://127.0.0.1:8000/api/messages/text \
  -H 'Content-Type: application/json' \
  -d '{"sessionId":"default-session","content":"你好"}'
```

Swagger 可视化调试：http://127.0.0.1:8000/swagger/

---

## 10. 复习 checklist

```
□ 知道程序从 main.go → cmd.go 启动
□ 知道 /api 前缀在 cmd.go 的 Group 里
□ 知道具体 path/method 在 api/*/v1/*.go 的 g.Meta 里
□ 知道 Controller 只转调 service，业务在 service 里写
□ 知道 TextReq → Text() 的命名约定
□ 知道响应被 MiddlewareHandlerResponse 包成 {code, message, data}
□ 知道消息存在 store.go 内存里，LLM 在 llm.go
□ 会用 rg 或 IDE 从路径追到 service 实现
```

---

## 11. 相关文档

- [后端实现说明.md](./后端实现说明.md) — API 清单、请求响应示例、配置说明
- [../部署与启动说明.md](../部署与启动说明.md) — Docker / Go / Flutter 启动
- [../Flutter客户端实现说明.md](../Flutter客户端实现说明.md) — 客户端如何调这些接口
