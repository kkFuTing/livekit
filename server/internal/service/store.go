package service

import (
	"sync"

	"livekit/server/internal/model"

	"github.com/gogf/gf/v2/errors/gerror"
)

type messageStore struct {
	mu       sync.RWMutex
	messages map[string][]model.Message
}

var defaultMessageStore = newMessageStore()

func newMessageStore() *messageStore {
	return &messageStore{
		messages: make(map[string][]model.Message),
	}
}

func (s *messageStore) appendMessage(sessionId string, msg model.Message) model.Message {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.messages[sessionId] = append(s.messages[sessionId], msg)
	return msg
}

func (s *messageStore) listMessages(sessionId string) []model.Message {
	s.mu.RLock()
	defer s.mu.RUnlock()
	items := s.messages[sessionId]
	if len(items) == 0 {
		return []model.Message{}
	}
	copied := make([]model.Message, len(items))
	copy(copied, items)
	return copied
}

func (s *messageStore) recentChatHistory(sessionId string, limit int) []chatMessage {
	items := s.listMessages(sessionId)
	if limit <= 0 || len(items) == 0 {
		return nil
	}
	start := 0
	if len(items) > limit {
		start = len(items) - limit
	}
	history := make([]chatMessage, 0, len(items)-start)
	for _, item := range items[start:] {
		role := "user"
		if item.Role == "agent" {
			role = "assistant"
		}
		text := item.ContentText
		if text == "" && item.Type == "voice" {
			text = "[语音消息]"
		}
		if text == "" {
			continue
		}
		history = append(history, chatMessage{Role: role, Content: text})
	}
	return history
}

type activeCallStore struct {
	mu    sync.RWMutex
	rooms map[string]string
}

func newActiveCallStore() *activeCallStore {
	return &activeCallStore{rooms: make(map[string]string)}
}

func (s *activeCallStore) set(roomId, sessionId string) {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.rooms[roomId] = sessionId
}

func (s *activeCallStore) getSession(roomId string) (string, bool) {
	s.mu.RLock()
	defer s.mu.RUnlock()
	sessionId, ok := s.rooms[roomId]
	return sessionId, ok
}

func (s *activeCallStore) delete(roomId string) {
	s.mu.Lock()
	defer s.mu.Unlock()
	delete(s.rooms, roomId)
}

func (s *activeCallStore) mustGetSession(roomId string) (string, error) {
	sessionId, ok := s.getSession(roomId)
	if !ok {
		return "", gerror.Newf("active call not found for room %s", roomId)
	}
	return sessionId, nil
}
