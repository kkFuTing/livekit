package call

import (
	"context"

	v1 "livekit/server/api/call/v1"
	"livekit/server/internal/service"
)

func (c *ControllerV1) Token(ctx context.Context, req *v1.TokenReq) (res *v1.TokenRes, err error) {
	return service.Call().Token(ctx, req)
}

func (c *ControllerV1) End(ctx context.Context, req *v1.EndReq) (res *v1.EndRes, err error) {
	return service.Call().End(ctx, req)
}
