package message

import (
	"context"

	v1 "livekit/server/api/message/v1"
)

type IMessageV1 interface {
	List(ctx context.Context, req *v1.ListReq) (res *v1.ListRes, err error)
	Text(ctx context.Context, req *v1.TextReq) (res *v1.TextRes, err error)
	Voice(ctx context.Context, req *v1.VoiceReq) (res *v1.VoiceRes, err error)
}
