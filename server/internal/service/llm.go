package service

import (
	"bytes"
	"context"
	"encoding/json"
	"io"
	"net/http"
	"strings"
	"time"

	"github.com/gogf/gf/v2/errors/gerror"
	"github.com/gogf/gf/v2/frame/g"
	"github.com/gogf/gf/v2/os/gctx"
)

type sLLM struct{}

func llm() *sLLM {
	return &sLLM{}
}

type chatMessage struct {
	Role    string `json:"role"`
	Content string `json:"content"`
}

type chatRequest struct {
	Model    string        `json:"model"`
	Messages []chatMessage `json:"messages"`
}

type chatResponse struct {
	Choices []struct {
		Message chatMessage `json:"message"`
	} `json:"choices"`
	Error *struct {
		Message string `json:"message"`
	} `json:"error"`
}

func (s *sLLM) enabled() bool {
	return g.Cfg().MustGet(gctx.GetInitCtx(), "llm.enabled", false).Bool()
}

func (s *sLLM) Reply(ctx context.Context, history []chatMessage, userText string) (string, error) {
	userText = strings.TrimSpace(userText)
	if userText == "" {
		return "", gerror.New("user text is empty")
	}

	if !s.enabled() {
		return "收到：" + userText + "。（当前为演示模式，请在配置中开启 llm.enabled 并填写 API Key）", nil
	}

	apiKey := g.Cfg().MustGet(ctx, "llm.apiKey").String()
	if apiKey == "" {
		return "", gerror.New("llm.apiKey is not configured")
	}

	messages := make([]chatMessage, 0, len(history)+2)
	systemPrompt := g.Cfg().MustGet(ctx, "llm.systemPrompt").String()
	if systemPrompt != "" {
		messages = append(messages, chatMessage{Role: "system", Content: systemPrompt})
	}
	messages = append(messages, history...)
	messages = append(messages, chatMessage{Role: "user", Content: userText})

	body, err := json.Marshal(chatRequest{
		Model:    g.Cfg().MustGet(ctx, "llm.model", "gpt-4o-mini").String(),
		Messages: messages,
	})
	if err != nil {
		return "", gerror.Wrap(err, "failed to marshal llm request")
	}

	baseURL := strings.TrimRight(g.Cfg().MustGet(ctx, "llm.baseUrl", "https://api.openai.com/v1").String(), "/")
	req, err := http.NewRequestWithContext(ctx, http.MethodPost, baseURL+"/chat/completions", bytes.NewReader(body))
	if err != nil {
		return "", gerror.Wrap(err, "failed to create llm request")
	}
	req.Header.Set("Content-Type", "application/json")
	req.Header.Set("Authorization", "Bearer "+apiKey)

	client := &http.Client{Timeout: 60 * time.Second}
	resp, err := client.Do(req)
	if err != nil {
		return "", gerror.Wrap(err, "llm request failed")
	}
	defer resp.Body.Close()

	respBody, err := io.ReadAll(resp.Body)
	if err != nil {
		return "", gerror.Wrap(err, "failed to read llm response")
	}

	var parsed chatResponse
	if err = json.Unmarshal(respBody, &parsed); err != nil {
		return "", gerror.Wrap(err, "failed to parse llm response")
	}
	if parsed.Error != nil {
		return "", gerror.Newf("llm error: %s", parsed.Error.Message)
	}
	if len(parsed.Choices) == 0 {
		return "", gerror.New("llm returned empty choices")
	}
	return strings.TrimSpace(parsed.Choices[0].Message.Content), nil
}
