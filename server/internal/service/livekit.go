package service

import (
	"context"
	"time"

	"github.com/gogf/gf/v2/errors/gerror"
	"github.com/gogf/gf/v2/frame/g"
	"github.com/gogf/gf/v2/os/gctx"
	"github.com/livekit/protocol/auth"
	livekit "github.com/livekit/protocol/livekit"
	lksdk "github.com/livekit/server-sdk-go/v2"
)

type sLiveKit struct{}

func liveKit() *sLiveKit {
	return &sLiveKit{}
}

func (s *sLiveKit) url() string {
	return g.Cfg().MustGet(gctx.GetInitCtx(), "livekit.url").String()
}

func (s *sLiveKit) host() string {
	return g.Cfg().MustGet(gctx.GetInitCtx(), "livekit.host").String()
}

func (s *sLiveKit) apiKey() string {
	return g.Cfg().MustGet(gctx.GetInitCtx(), "livekit.apiKey").String()
}

func (s *sLiveKit) apiSecret() string {
	return g.Cfg().MustGet(gctx.GetInitCtx(), "livekit.apiSecret").String()
}

func (s *sLiveKit) tokenTTL() time.Duration {
	ttl := g.Cfg().MustGet(gctx.GetInitCtx(), "livekit.tokenTTL", "24h").String()
	d, err := time.ParseDuration(ttl)
	if err != nil {
		return 24 * time.Hour
	}
	return d
}

func (s *sLiveKit) CreateToken(ctx context.Context, roomId, identity string) (string, error) {
	if roomId == "" {
		return "", gerror.New("roomId is required")
	}
	if identity == "" {
		return "", gerror.New("identity is required")
	}

	at := auth.NewAccessToken(s.apiKey(), s.apiSecret())
	grant := &auth.VideoGrant{
		RoomJoin:     true,
		Room:         roomId,
		CanPublish:   boolPtr(true),
		CanSubscribe: boolPtr(true),
	}
	at.SetIdentity(identity).
		SetValidFor(s.tokenTTL()).
		AddGrant(grant)

	token, err := at.ToJWT()
	if err != nil {
		return "", gerror.Wrap(err, "failed to create livekit token")
	}
	return token, nil
}

func (s *sLiveKit) DispatchAgent(ctx context.Context, roomId, agentName string) error {
	if roomId == "" {
		return gerror.New("roomId is required")
	}
	if agentName == "" {
		return gerror.New("agentName is required")
	}

	client := lksdk.NewAgentDispatchServiceClient(s.host(), s.apiKey(), s.apiSecret())
	_, err := client.CreateDispatch(ctx, &livekit.CreateAgentDispatchRequest{
		Room:      roomId,
		AgentName: agentName,
	})
	if err != nil {
		return gerror.Wrap(err, "failed to dispatch agent")
	}
	return nil
}

func (s *sLiveKit) DeleteRoom(ctx context.Context, roomId string) error {
	if roomId == "" {
		return gerror.New("roomId is required")
	}
	client := lksdk.NewRoomServiceClient(s.host(), s.apiKey(), s.apiSecret())
	_, err := client.DeleteRoom(ctx, &livekit.DeleteRoomRequest{Room: roomId})
	if err != nil {
		return gerror.Wrap(err, "failed to delete livekit room")
	}
	return nil
}

func (s *sLiveKit) WsUrl() string {
	return s.url()
}

func boolPtr(v bool) *bool {
	return &v
}
