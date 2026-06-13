package service

import (
	"context"
	"fmt"
	"os"
	"path/filepath"
	"strings"
	"time"

	v1 "livekit/server/api/message/v1"
	"livekit/server/internal/consts"
	"livekit/server/internal/model"

	"github.com/gogf/gf/v2/errors/gerror"
	"github.com/gogf/gf/v2/frame/g"
	"github.com/gogf/gf/v2/os/gfile"
	"github.com/google/uuid"
)

type IMessage interface {
	List(ctx context.Context, req *v1.ListReq) (res *v1.ListRes, err error)
	Text(ctx context.Context, req *v1.TextReq) (res *v1.TextRes, err error)
	Voice(ctx context.Context, req *v1.VoiceReq) (res *v1.VoiceRes, err error)
}

type sMessage struct {
	store *messageStore
}

var messageService = &sMessage{store: defaultMessageStore}

func Message() IMessage {
	return messageService
}

func (s *sMessage) defaultSessionId(ctx context.Context) string {
	return g.Cfg().MustGet(ctx, "app.defaultSessionId", "default-session").String()
}

func (s *sMessage) List(ctx context.Context, req *v1.ListReq) (res *v1.ListRes, err error) {
	sessionId := req.SessionId
	if sessionId == "" {
		sessionId = s.defaultSessionId(ctx)
	}
	items := s.store.listMessages(sessionId)
	messages := make([]v1.MessageItem, 0, len(items))
	for _, item := range items {
		messages = append(messages, toMessageItem(item))
	}
	return &v1.ListRes{
		SessionId: sessionId,
		Messages:  messages,
	}, nil
}

func (s *sMessage) Text(ctx context.Context, req *v1.TextReq) (res *v1.TextRes, err error) {
	sessionId := req.SessionId
	if sessionId == "" {
		sessionId = s.defaultSessionId(ctx)
	}
	content := strings.TrimSpace(req.Content)
	if content == "" {
		return nil, gerror.New("message content is empty")
	}

	userMsg := s.store.appendMessage(sessionId, newMessage(sessionId, consts.RoleUser, consts.TypeText, content, "", 0))

	history := s.store.recentChatHistory(sessionId, 20)
	reply, err := llm().Reply(ctx, history[:len(history)-1], content)
	if err != nil {
		return nil, err
	}

	agentMsg := s.store.appendMessage(sessionId, newMessage(sessionId, consts.RoleAgent, consts.TypeText, reply, "", 0))

	return &v1.TextRes{
		UserMessage:  toMessageItem(userMsg),
		AgentMessage: toMessageItem(agentMsg),
	}, nil
}

func (s *sMessage) Voice(ctx context.Context, req *v1.VoiceReq) (res *v1.VoiceRes, err error) {
	sessionId := req.SessionId
	if sessionId == "" {
		sessionId = s.defaultSessionId(ctx)
	}
	if req.File == nil {
		return nil, gerror.New("voice file is required")
	}

	voiceDir := g.Cfg().MustGet(ctx, "storage.voiceDir", "storage/voice").String()
	if err = gfile.Mkdir(voiceDir); err != nil {
		return nil, gerror.Wrap(err, "failed to create voice storage directory")
	}

	ext := filepath.Ext(req.File.Filename)
	if ext == "" {
		ext = ".webm"
	}
	fileId := uuid.NewString()
	filename := fileId + ext
	savePath := filepath.Join(voiceDir, filename)

	src, err := req.File.Open()
	if err != nil {
		return nil, gerror.Wrap(err, "failed to open uploaded voice file")
	}
	defer src.Close()

	dst, err := os.OpenFile(savePath, os.O_CREATE|os.O_WRONLY|os.O_TRUNC, 0o644)
	if err != nil {
		return nil, gerror.Wrap(err, "failed to create voice file")
	}
	defer dst.Close()

	if _, err = dst.ReadFrom(src); err != nil {
		return nil, gerror.Wrap(err, "failed to save voice file")
	}

	urlPrefix := strings.TrimRight(g.Cfg().MustGet(ctx, "storage.voiceUrlPrefix", "/api/files/voice").String(), "/")
	audioUrl := fmt.Sprintf("%s/%s", urlPrefix, filename)

	userText := fmt.Sprintf("[用户发送了一条 %d 秒的语音消息]", max(req.DurationMs/1000, 1))
	userMsg := s.store.appendMessage(sessionId, newMessage(sessionId, consts.RoleUser, consts.TypeVoice, userText, audioUrl, req.DurationMs))

	history := s.store.recentChatHistory(sessionId, 20)
	reply, err := llm().Reply(ctx, history[:len(history)-1], "用户发来了一条语音消息，请用简短自然的中文回复，表示你已收到并愿意继续对话。")
	if err != nil {
		return nil, err
	}

	agentMsg := s.store.appendMessage(sessionId, newMessage(sessionId, consts.RoleAgent, consts.TypeText, reply, "", 0))

	return &v1.VoiceRes{
		UserMessage:  toMessageItem(userMsg),
		AgentMessage: toMessageItem(agentMsg),
	}, nil
}

func newMessage(sessionId, role, msgType, text, audioUrl string, durationMs int) model.Message {
	return model.Message{
		Id:              uuid.NewString(),
		SessionId:       sessionId,
		Role:            role,
		Type:            msgType,
		ContentText:     text,
		ContentAudioUrl: audioUrl,
		DurationMs:      durationMs,
		CreatedAt:       time.Now(),
	}
}

func toMessageItem(msg model.Message) v1.MessageItem {
	return v1.MessageItem{
		Id:              msg.Id,
		Role:            msg.Role,
		Type:            msg.Type,
		ContentText:     msg.ContentText,
		ContentAudioUrl: msg.ContentAudioUrl,
		DurationMs:      msg.DurationMs,
		CreatedAt:       msg.CreatedAt.Format(time.RFC3339),
	}
}

func max(a, b int) int {
	if a > b {
		return a
	}
	return b
}
