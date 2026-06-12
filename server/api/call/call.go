package call

import (
	"context"

	v1 "livekit/server/api/call/v1"
)

type ICallV1 interface {
	Token(ctx context.Context, req *v1.TokenReq) (res *v1.TokenRes, err error)
	End(ctx context.Context, req *v1.EndReq) (res *v1.EndRes, err error)
}
