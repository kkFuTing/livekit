package model

import "time"

type Message struct {
	Id              string
	SessionId       string
	Role            string
	Type            string
	ContentText     string
	ContentAudioUrl string
	DurationMs      int
	CreatedAt       time.Time
}
