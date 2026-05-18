# Trayini.ai Streaming Server — Makefile

COMPOSE := docker compose
NAME := trayini-stream

.PHONY: up down restart logs status clean test-stream test-watch shell auth-keys generate-token security-deploy

up:
	$(COMPOSE) up -d --build

down:
	$(COMPOSE) down -v

restart:
	$(COMPOSE) restart

logs:
	$(COMPOSE) logs -f

status:
	$(COMPOSE) ps
	@echo "---"
	@curl -s http://localhost:8090/health || echo "Server not responding"

clean:
	$(COMPOSE) down -v
	$(COMPOSE) rm -f
	sudo rm -rf hls/* || rm -rf hls/* || true

shell:
	docker exec -it trayini-rtmp /bin/sh

auth-keys:
	@echo "Current allowed legacy keys (disabled by default):"
	@cat auth/keys.txt | grep -v '^#' | grep -v '^$$' || echo "(none configured)"

generate-token:
	@cd auth && python3 generate_token.py $(name)

# Security ---------------------------------------------------------------------

security-deploy:
	@echo "Running host security hardening (requires sudo)..."
	@sudo bash security/harden.sh

test-stream:
	@echo "Sending 15s test stream to rtmp://localhost:1935/live/test..."
	@echo "NOTE: Auth is enabled. Generate a token first: make generate-token name=test"
	@ffmpeg -f lavfi -i testsrc=duration=15:size=640x480:rate=30 \
		-f lavfi -i sine=frequency=1000:duration=15 \
		-pix_fmt yuv420p -c:v libx264 -preset ultrafast -b:v 500k -g 60 \
		-c:a aac -b:a 128k -f flv rtmp://localhost:1935/live/test \
		-loglevel error || echo "Test failed — is the server running? Check token."

test-watch:
	@echo "Checking HLS manifest..."
	@curl -s http://localhost:8090/hls/test/index.m3u8 || echo "No HLS found — run 'make test-stream' first"
