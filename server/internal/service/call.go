package service

import (
	"context"

	v1 "livekit/server/api/call/v1"
	"livekit/server/internal/consts"

	"github.com/gogf/gf/v2/errors/gerror"
	"github.com/gogf/gf/v2/frame/g"
	"github.com/google/uuid"
)

type ICall interface {
	Token(ctx context.Context, req *v1.TokenReq) (res *v1.TokenRes, err error)
	End(ctx context.Context, req *v1.EndReq) (res *v1.EndRes, err error)
}

type sCall struct {
	calls *activeCallStore
}

var callService = &sCall{calls: newActiveCallStore()}

func Call() ICall {
	return callService
}

func (s *sCall) defaultSessionId(ctx context.Context) string {
	return g.Cfg().MustGet(ctx, "app.defaultSessionId", "default-session").String()
}

func (s *sCall) defaultUserId(ctx context.Context) string {
	return g.Cfg().MustGet(ctx, "app.defaultUserId", "dev-user").String()
}

func (s *sCall) Token(ctx context.Context, req *v1.TokenReq) (res *v1.TokenRes, err error) {
	sessionId := req.SessionId
	if sessionId == "" {
		sessionId = s.defaultSessionId(ctx)
	}

	identity := s.defaultUserId(ctx)
	roomId := "call-" + uuid.NewString()

	token, err := liveKit().CreateToken(ctx, roomId, identity)
	if err != nil {
		return nil, err
	}

	s.calls.set(roomId, sessionId)

	if g.Cfg().MustGet(ctx, "agent.enabled", false).Bool() {
		agentName := g.Cfg().MustGet(ctx, "agent.agentName", "voice-assistant").String()
		if err = liveKit().DispatchAgent(ctx, roomId, agentName); err != nil {
			g.Log().Errorf(ctx, "dispatch agent failed: room=%s agent=%s err=%+v", roomId, agentName, err)
			return nil, gerror.Wrap(err, "failed to dispatch voice agent")
		}
		g.Log().Infof(ctx, "agent dispatched: room=%s agent=%s", roomId, agentName)
	}

	return &v1.TokenRes{
		Token:     token,
		RoomId:    roomId,
		Url:       liveKit().WsUrl(),
		Identity:  identity,
		SessionId: sessionId,
	}, nil
}

func (s *sCall) End(ctx context.Context, req *v1.EndReq) (res *v1.EndRes, err error) {
	sessionId, ok := s.calls.getSession(req.RoomId)
	if !ok {
		sessionId = s.defaultSessionId(ctx)
	}

	if err = liveKit().DeleteRoom(ctx, req.RoomId); err != nil {
		g.Log().Warningf(ctx, "delete livekit room failed: %+v", err)
	}

	s.calls.delete(req.RoomId)

	defaultMessageStore.appendMessage(sessionId, newMessage(sessionId, consts.RoleAgent, consts.TypeText,
		"语音通话已结束。", "", 0))

	return &v1.EndRes{RoomId: req.RoomId}, nil
}
