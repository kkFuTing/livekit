package message

import (
	"livekit/server/api/message"
)

type ControllerV1 struct{}

func NewV1() message.IMessageV1 {
	return &ControllerV1{}
}
