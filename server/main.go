package main

import (
	_ "livekit/server/internal/packed"

	"livekit/server/internal/cmd"

	"github.com/gogf/gf/v2/os/gctx"
)

func main() {
	cmd.Main.Run(gctx.GetInitCtx())
}
