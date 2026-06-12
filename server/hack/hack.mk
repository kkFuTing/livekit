ROOT_DIR    := $(shell dirname $(realpath $(lastword $(MAKEFILE_LIST))))/..
SERVER_DIR  := $(ROOT_DIR)

.PHONY: run tidy build

run:
	cd $(SERVER_DIR) && go run main.go

tidy:
	cd $(SERVER_DIR) && go mod tidy

build:
	cd $(SERVER_DIR) && go build -o bin/livekit-api main.go
