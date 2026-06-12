# 1. 启动 LiveKit（项目根目录）
docker compose up -d

# 2. 启动 API
cd server
go mod tidy
make run


是的，已按 GoFrame 规范实现，并遵循你项目里的 goframe SKILL：

工程分层：api（接口定义）→ controller（入口）→ service（业务实现）
业务逻辑直接写在 service，未使用 logic 目录
未手动创建 dao / do / entity
错误处理使用 gerror
配置在 manifest/config/config.yaml
当前环境未安装 Go / gf CLI，因此是手动按 GoFrame 标准目录搭建的；你本机装好 Go 后可在 server/ 下执行 go mod tidy && make run。


项目结构
server/
├── api/                    # 请求/响应定义 + 路由 Meta
│   ├── call/v1/
│   └── message/v1/
├── internal/
│   ├── cmd/                # 启动入口、CORS、语音文件静态访问
│   ├── controller/         # 薄控制器，转调 service
│   ├── service/            # 业务实现（LiveKit / 消息 / LLM）
│   ├── model/
│   └── consts/
├── manifest/config/config.yaml
├── main.go
└── Makefile