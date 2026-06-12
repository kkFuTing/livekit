package v1

import "github.com/gogf/gf/v2/frame/g"

type TokenReq struct {
	g.Meta    `path:"/call/token" method:"post" tags:"Call" summary:"获取 LiveKit 通话 Token"`
	SessionId string `json:"sessionId" dc:"会话 ID，可选，默认使用配置中的会话"`
}

type TokenRes struct {
	Token     string `json:"token" dc:"LiveKit JWT"`
	RoomId    string `json:"roomId" dc:"房间 ID"`
	Url       string `json:"url" dc:"LiveKit WebSocket 地址"`
	Identity  string `json:"identity" dc:"参与者身份"`
	SessionId string `json:"sessionId" dc:"会话 ID"`
}

type EndReq struct {
	g.Meta `path:"/call/end" method:"post" tags:"Call" summary:"结束通话"`
	RoomId string `json:"roomId" v:"required#房间 ID 不能为空" dc:"房间 ID"`
}

type EndRes struct {
	RoomId string `json:"roomId"`
}
