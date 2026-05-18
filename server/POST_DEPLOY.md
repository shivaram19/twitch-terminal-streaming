# Post-Deployment Guide — DNS, SSL, and Network Setup

**Server IP:** `YOUR_SERVER_IP` (replace with your actual public IP)  
**Domain:** `your-domain.com` (replace with your actual domain)

---

## 1. DNS Configuration

### Where to Configure

Log into your **domain registrar** or **DNS provider** (where you bought `your-domain.com`).
Common providers: Cloudflare, Namecheap, GoDaddy, Google Domains, AWS Route53.

### What to Add

Create an **A record** pointing a subdomain to your server:

| Type | Name | Value | TTL |
|---|---|---|---|
| A | `live` | `YOUR_SERVER_IP` | 300 (5 min) |

This makes `live.your-domain.com` resolve to your server.

**Optional:** Add another for redundancy:
| Type | Name | Value | TTL |
|---|---|---|---|
| A | `stream` | `YOUR_SERVER_IP` | 300 |

### Verify DNS Propagation

```bash
# Check if it resolves
dig live.your-domain.com +short

# Should return YOUR_SERVER_IP
```

DNS propagation takes 1 minute to 24 hours depending on your provider. Cloudflare is usually instant.

---

## 2. Azure Network Security Group (Critical)

Your Azure VM has a **Network Security Group (NSG)** that blocks most ports by default. You MUST open these ports.

### Step-by-Step (Azure Portal)

1. Go to [portal.azure.com](https://portal.azure.com)
2. Navigate to your VM: **Virtual Machines** → `dev-workstation` (or your VM name)
3. Click **Networking** in the left sidebar
4. Click **Add inbound port rule**

Add these rules:

| Priority | Name | Port | Protocol | Action | Source | Destination |
|---|---|---|---|---|---|---|
| 100 | `Allow-HTTP` | 80 | TCP | Allow | Any | Any |
| 110 | `Allow-HTTPS` | 443 | TCP | Allow | Any | Any |
| 120 | `Allow-RTMP` | 1935 | TCP | Allow | Any | Any |
| 130 | `Allow-SSH` | 22 | TCP | Allow | Any | Any |

**Note:** `22` is probably already open. You need to add `80`, `443`, and `1935`.

### Verify from Outside

From your local machine:

```bash
# Test RTMP port
telnet YOUR_SERVER_IP 1935

# Test HTTP port
curl -I http://YOUR_SERVER_IP:8090/health
```

If both respond, the NSG is correct.

---

## 3. Host Nginx Reverse Proxy + SSL

The Docker container exposes port `8090` for HTTP/HLS. You want visitors to use `https://live.your-domain.com` on standard ports (80/443).

### Install Host Nginx

```bash
sudo apt update
sudo apt install nginx certbot python3-certbot-nginx
```

### Copy the Proxy Config

```bash
sudo cp /opt/stream-server/nginx/host-proxy.conf /etc/nginx/sites-available/live.your-domain.com
sudo ln -s /etc/nginx/sites-available/live.your-domain.com /etc/nginx/sites-enabled/
sudo nginx -t
sudo systemctl reload nginx
```

### Obtain SSL Certificate

```bash
sudo certbot --nginx -d live.your-domain.com
```

Follow the prompts. Certbot will:
1. Verify you own the domain (via the A record)
2. Generate SSL certificates
3. Auto-update the nginx config with HTTPS

### Auto-Renewal

Certbot installs a cron job automatically. Verify:

```bash
sudo certbot renew --dry-run
```

---

## 4. Full End-to-End Test

### Server-Side

```bash
# SSH to your server
ssh your-user@YOUR_SERVER_IP

# Generate a stream token
cd /opt/stream-server
HMAC_SECRET_FILE=/opt/stream-server/secrets/hmac_secret.txt python3 auth/generate_token.py mystream

# Copy the token output
```

### Client-Side (Your Local Machine)

```bash
# In the twitch-terminal-streaming repo
echo "YOUR_TOKEN_HERE" > twitch_key

# Stream to your server
CFG_CUSTOM_URL="rtmp://live.your-domain.com/live" \
  CFG_MODE=terminal \
  CFG_QUALITY=ultrafast \
  CFG_OUTRES=854x480 \
  CFG_FPS=24 \
  CFG_THREADS=2 \
  CFG_CBR=1500k \
  ./bin/twitch-stream --terminal --no-audio
```

### Watch the Stream

Open in browser:
```
https://live.your-domain.com/?key=mystream
```

You should see your terminal/desktop in the video player.

---

## 5. Troubleshooting Matrix

| Symptom | Root Cause | Fix |
|---|---|---|
| `Connection timed out` on RTMP | Azure NSG blocking 1935 | Add inbound rule in Azure Portal |
| `Connection refused` on HTTP | Container not running | `docker compose up -d` |
| `Cannot read RTMP handshake` | Auth rejected token | Generate fresh token, check token matches stream name |
| `403 Forbidden` on publish | Token invalid or expired | Regenerate token |
| `SSL_ERROR` in browser | Cert not issued | Wait for DNS propagation, re-run certbot |
| `nginx 502 Bad Gateway` | Container down or port wrong | Check `docker compose ps`, verify proxy_pass to 8090 |
| High CPU / laggy stream | Preset too slow for machine | Use `ultrafast`, lower resolution, reduce FPS |
| Black player, no video | Streamer not running | Start ffmpeg stream first, player auto-reconnects |
| `speed < 1.0x` in ffmpeg | CPU can't encode fast enough | Lower resolution, lower FPS, or use NVENC GPU encoding |

---

## 6. Security Checklist (Post-Deploy)

```bash
# On the server
sudo ufw status verbose          # Should show 22, 80, 443, 1935
sudo fail2ban-client status      # Should show 5 jails active
docker ps                        # Should show rtmp-server and auth-server
curl -s https://live.your-domain.com/health   # Should return "OK"
```

---

## 7. Optional: Custom Domain for RTMP Ingest

By default, RTMP ingest uses the raw IP or `live.your-domain.com`. If you want a dedicated subdomain:

```bash
# DNS
stream.your-domain.com → YOUR_SERVER_IP

# Stream to:
rtmp://stream.your-domain.com/live/mystream
```

The web player can stay on `live.your-domain.com` while RTMP uses `stream.your-domain.com`.

---

## Quick Reference Commands

```bash
# Restart everything
ssh your-user@YOUR_SERVER_IP "cd /opt/stream-server && docker compose restart"

# View logs
ssh your-user@YOUR_SERVER_IP "cd /opt/stream-server && docker compose logs -f"

# Ban an IP manually
ssh your-user@YOUR_SERVER_IP "sudo fail2ban-client set nginx-auth banip 1.2.3.4"

# Check disk usage (HLS can fill tmpfs)
ssh your-user@YOUR_SERVER_IP "df -h /tmp/hls"
```
