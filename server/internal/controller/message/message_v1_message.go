package message

import (
	"context"

	v1 "livekit/server/api/message/v1"
	"livekit/server/internal/service"
)

func (c *ControllerV1) List(ctx context.Context, req *v1.ListReq) (res *v1.ListRes, err error) {
	return service.Message().List(ctx, req)
}

func (c *ControllerV1) Text(ctx context.Context, req *v1.TextReq) (res *v1.TextRes, err error) {
	return service.Message().Text(ctx, req)
}

func (c *ControllerV1) Voice(ctx context.Context, req *v1.VoiceReq) (res *v1.VoiceRes, err error) {
	return service.Message().Voice(ctx, req)
}
