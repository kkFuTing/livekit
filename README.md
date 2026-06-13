# 快速启动

```bash
# 1. LiveKit（项目根目录，需先安装 Docker）
docker compose up -d

# 2. 配置并启动 Python Agent（语音通话 AI）
cd agent
cp .env.example .env   # 编辑 .env，填入 DASHSCOPE_API_KEY
python3 -m venv .venv && source .venv/bin/activate   # 首次；之后只需 source .venv/bin/activate
pip install -r requirements.txt
python agent.py dev

# 3. 启动 Go API（另开终端）
cd server
go mod tidy
make run

# 4. Flutter 真机（另开终端，改好局域网 IP）
cd app
flutter run -d <设备ID>
```

Swagger：http://127.0.0.1:8000/swagger/

**Key 填哪里、换电脑部署、真机 IP** 详见 [docs/部署与启动说明.md](./docs/部署与启动说明.md)
