package v1

import (
	"github.com/gogf/gf/v2/frame/g"
	"github.com/gogf/gf/v2/net/ghttp"
)

type ListReq struct {
	g.Meta    `path:"/messages" method:"get" tags:"Message" summary:"获取当前会话消息列表"`
	SessionId string `json:"sessionId" in:"query" dc:"会话 ID，可选"`
}

type ListRes struct {
	SessionId string       `json:"sessionId"`
	Messages  []MessageItem `json:"messages"`
}

type TextReq struct {
	g.Meta    `path:"/messages/text" method:"post" tags:"Message" summary:"发送文字消息"`
	SessionId string `json:"sessionId" dc:"会话 ID，可选"`
	Content   string `json:"content" v:"required|min-length:1#消息内容不能为空" dc:"文字内容"`
}

type TextRes struct {
	UserMessage  MessageItem `json:"userMessage"`
	AgentMessage MessageItem `json:"agentMessage"`
}

type VoiceReq struct {
	g.Meta     `path:"/messages/voice" method:"post" mime:"multipart/form-data" tags:"Message" summary:"发送语音消息"`
	SessionId  string            `json:"sessionId" dc:"会话 ID，可选"`
	DurationMs int               `json:"durationMs" dc:"语音时长（毫秒）"`
	File       *ghttp.UploadFile `json:"file" type:"file" v:"required#请上传语音文件"`
}

type VoiceRes struct {
	UserMessage  MessageItem `json:"userMessage"`
	AgentMessage MessageItem `json:"agentMessage"`
}

type MessageItem struct {
	Id              string `json:"id"`
	Role            string `json:"role"`
	Type            string `json:"type"`
	ContentText     string `json:"contentText,omitempty"`
	ContentAudioUrl string `json:"contentAudioUrl,omitempty"`
	DurationMs      int    `json:"durationMs,omitempty"`
	CreatedAt       string `json:"createdAt"`
}
