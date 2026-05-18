# StreamServer Streaming Server — Production Deployment Guide

**Date:** 2026-05-17  
**Version:** 2.0  
**Scope:** Full production deployment on your-domain.com

---

## What's Included

- **nginx-rtmp** — RTMP ingest + HLS output
- **Python auth service** — Key-based publish authentication
- **Video.js web player** — Auto-reconnect, dark theme, status badges
- **Makefile** — Common operations (`make up`, `make test-stream`, etc.)
- **deploy.sh** — One-command remote deployment
- **systemd service** — Auto-start on boot

---

## Prerequisites

- VPS with public IP (2 vCPU, 2GB RAM minimum)
- Domain `your-domain.com` → A record pointing to VPS
- Docker + Docker Compose installed on VPS
- `rsync` and `ssh` on your local machine

---

## Quick Deploy (One Command)

```bash
./deploy.sh root@your-domain.com
```

This uploads everything, starts services, and runs health checks.

---

## Manual Deploy

### 1. Upload Files

```bash
rsync -avz --delete --exclude='hls/*' ./ root@your-domain.com:/opt/stream-server/
ssh root@your-domain.com
```

### 2. Configure Stream Keys

```bash
cd /opt/stream-server
echo "mystream" >> auth/keys.txt
echo "live_abc123" >> auth/keys.txt
```

Only these keys can publish. If `keys.txt` is empty or commented out, **all streams are allowed** (development mode).

### 3. Start Services

```bash
cd /opt/stream-server
docker compose up -d --build
```

### 4. Verify

```bash
curl http://localhost:8080/health          # nginx RTMP
curl http://localhost:8080/api/health      # auth service
curl http://localhost:8080/                # web player
```

### 5. Test Stream

From your **local machine**:

```bash
# In the twitch-stream project root
echo "mystream" > twitch_key
CFG_CUSTOM_URL="rtmp://your-domain.com/live" ./bin/twitch-stream --terminal
```

Or with ffmpeg directly:

```bash
ffmpeg -f lavfi -i testsrc=duration=10:size=640x480:rate=30 \
       -pix_fmt yuv420p -c:v libx264 -preset ultrafast \
       -f flv rtmp://your-domain.com/live/mystream
```

### 6. Watch

Open in browser:
```
https://your-domain.com/?key=mystream
```

---

## SSL / HTTPS (Let's Encrypt)

### Option A: Host Nginx Reverse Proxy (Recommended)

If you run nginx on the host already:

```nginx
server {
    listen 443 ssl http2;
    server_name your-domain.com;

    ssl_certificate /etc/letsencrypt/live/your-domain.com/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/your-domain.com/privkey.pem;

    location / {
        proxy_pass http://localhost:8080;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
    }
}

server {
    listen 80;
    server_name your-domain.com;
    return 301 https://$host$request_uri;
}
```

```bash
certbot --nginx -d your-domain.com
```

### Option B: Docker with SSL Certificates

Mount certificates into the container and update `nginx.conf` with `listen 443 ssl`.

---

## Systemd Auto-Start

```bash
scp stream-server.service root@your-domain.com:/etc/systemd/system/
ssh root@your-domain.com "systemctl daemon-reload && systemctl enable --now stream-server"
```

---

## Firewall

```bash
ufw allow 22/tcp      # SSH
ufw allow 80/tcp      # HTTP
ufw allow 443/tcp     # HTTPS
ufw allow 1935/tcp    # RTMP ingest
ufw enable
```

---

## Operations

```bash
# View all logs
docker compose logs -f

# View only RTMP logs
docker compose logs -f rtmp

# View auth logs
docker compose logs -f auth

# Restart everything
make restart

# Clean HLS cache
make clean

# Add a new stream key
echo "newkey" >> auth/keys.txt
# No restart needed — keys are read on each publish

# Check active streams
docker exec rtmp-server ls /tmp/hls/
```

---

## Architecture

```
[ Streamer (Your Machine) ]
    ffmpeg → RTMP → your-domain.com:1935

[ StreamServer VPS ]
    nginx-rtmp (Docker)
        ├── RTMP ingest :1935
        ├── Auth hook → auth:5000 (keys.txt validation)
        ├── HLS fragments → /tmp/hls/{key}/
        └── HTTP serve :8080 (player + HLS)

[ Viewer Browser ]
    HTTPS → your-domain.com → HLS (video.js)
```

---

## Troubleshooting

| Symptom | Fix |
|---|---|
| "Cannot publish" | Add your key to `auth/keys.txt` |
| "Server not responding" | Check `docker compose ps` and logs |
| Black player, no video | Start streaming first. Player auto-reconnects. |
| High CPU | Lower `CFG_CBR` or use `ultrafast` preset |
| No HLS files | Ensure stream uses H.264 (`libx264`) + AAC |

---

## References

[^1]: nginx-rtmp-module. https://github.com/arut/nginx-rtmp-module  
[^2]: Video.js. https://videojs.com  
[^3]: Docker Compose. https://docs.docker.com/compose/
