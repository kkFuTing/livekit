package cmd

import (
	"context"
	"path/filepath"

	"livekit/server/internal/controller/call"
	"livekit/server/internal/controller/message"

	"github.com/gogf/gf/v2/frame/g"
	"github.com/gogf/gf/v2/net/ghttp"
	"github.com/gogf/gf/v2/os/gcmd"
	"github.com/gogf/gf/v2/os/gfile"
)

var Main = gcmd.Command{
	Name:  "main",
	Usage: "main",
	Brief: "LiveKit API Server",
	Func: func(ctx context.Context, parser *gcmd.Parser) (err error) {
		s := g.Server()
		s.Group("/api", func(group *ghttp.RouterGroup) {
			group.Middleware(ghttp.MiddlewareHandlerResponse)
			group.Middleware(middlewareCORS)
			group.Bind(
				call.NewV1(),
				message.NewV1(),
			)
			group.GET("/files/voice/:file", serveVoiceFile)
		})
		s.Run()
		return nil
	},
}

func middlewareCORS(r *ghttp.Request) {
	r.Response.CORSDefault()
	r.Middleware.Next()
}

func serveVoiceFile(r *ghttp.Request) {
	filename := filepath.Base(r.Get("file").String())
	if filename == "" || filename == "." {
		r.Response.WriteStatus(404)
		return
	}

	voiceDir := g.Cfg().MustGet(r.Context(), "storage.voiceDir", "storage/voice").String()
	fullPath := filepath.Join(voiceDir, filename)
	if !gfile.Exists(fullPath) {
		r.Response.WriteStatus(404)
		return
	}
	r.Response.ServeFile(fullPath)
}
