package call

import (
	"livekit/server/api/call"
)

type ControllerV1 struct{}

func NewV1() call.ICallV1 {
	return &ControllerV1{}
}
