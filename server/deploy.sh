#!/bin/bash
#
# deploy.sh — Hardened production deployment for your-domain.com streaming server
#

set -euo pipefail

REMOTE_HOST="${1:-}"
REMOTE_PATH="/opt/stream-server"

if [[ -z "$REMOTE_HOST" ]]; then
    echo "Usage: $0 <user@host>"
    echo "Example: $0 root@YOUR_SERVER_IP"
    exit 1
fi

echo "============================================================"
echo "StreamServer Streaming Server — Hardened Deploy"
echo "============================================================"
echo "Target: $REMOTE_HOST:$REMOTE_PATH"
echo ""

# 1. Local validation ----------------------------------------------------------
echo "[1/7] Validating local configuration..."
bash -n auth/auth_server.py
bash -n auth/generate_token.py
bash -n security/harden.sh
bash -n ../bin/twitch-stream
python3 -m py_compile auth/auth_server.py
python3 -m py_compile auth/generate_token.py
for f in nginx/nginx.conf docker-compose.yml; do
    if [[ ! -f "$f" ]]; then
        echo "[ERROR] Missing file: $f"
        exit 1
    fi
done
echo "      OK"

# 2. Ensure secrets exist ------------------------------------------------------
echo "[2/7] Checking secrets..."
if [[ ! -f secrets/hmac_secret.txt ]]; then
    echo "[ERROR] HMAC secret missing. Run: openssl rand -hex 32 > secrets/hmac_secret.txt"
    exit 1
fi
if [[ $(stat -c %a secrets/hmac_secret.txt) != "600" ]]; then
    echo "[WARN] Fixing HMAC secret permissions..."
    chmod 600 secrets/hmac_secret.txt
fi
echo "      OK"

# 3. Upload files --------------------------------------------------------------
echo "[3/7] Uploading server files..."
ssh "$REMOTE_HOST" "mkdir -p $REMOTE_PATH/hls $REMOTE_PATH/www $REMOTE_PATH/auth $REMOTE_PATH/secrets $REMOTE_PATH/security/fail2ban" || true
rsync -avz --delete \
    --exclude='hls/*' \
    --exclude='*.log' \
    --exclude='__pycache__' \
    ./ "$REMOTE_HOST:$REMOTE_PATH/"
echo "      OK"

# 4. Remote permissions --------------------------------------------------------
echo "[4/7] Setting remote permissions..."
ssh "$REMOTE_HOST" "chmod 600 $REMOTE_PATH/secrets/hmac_secret.txt; chmod 755 $REMOTE_PATH/security/harden.sh"
echo "      OK"

# 5. Start services ------------------------------------------------------------
echo "[5/7] Starting Docker services..."
ssh "$REMOTE_HOST" "cd $REMOTE_PATH && docker compose up -d --build"
echo "      OK"

# 6. Health checks -------------------------------------------------------------
echo "[6/7] Running health checks..."
sleep 5
HEALTH=$(ssh "$REMOTE_HOST" "curl -s http://localhost:8090/health" || echo "FAIL")
if [[ "$HEALTH" == "OK" ]]; then
    echo "      OK — RTMP/web server responding"
else
    echo "      WARN — RTMP/web server not responding yet (check logs)"
fi

AUTH_HEALTH=$(ssh "$REMOTE_HOST" "curl -s http://localhost:5001/health" || echo "FAIL")
if [[ "$AUTH_HEALTH" == "AUTH_OK" ]]; then
    echo "      OK — Auth server responding"
else
    echo "      WARN — Auth server not responding yet"
fi

# 7. Security hardening reminder -----------------------------------------------
echo "[7/7] Security hardening..."
echo "      To harden the host, run ONCE on the remote server:"
echo "        ssh $REMOTE_HOST 'cd $REMOTE_PATH && sudo bash security/harden.sh'"
echo ""
echo "      To obtain SSL certificates:"
echo "        ssh $REMOTE_HOST 'sudo certbot --nginx -d live.your-domain.com'"
echo ""

echo "============================================================"
echo "Deploy complete!"
echo ""
echo "Next steps:"
echo "  1. Generate a stream token:"
echo "     ssh $REMOTE_HOST 'cd $REMOTE_PATH && python3 auth/generate_token.py mystream'"
echo "  2. Stream from your machine:"
echo "     echo '<TOKEN>' > twitch_key"
echo "     CFG_CUSTOM_URL='rtmp://$REMOTE_HOST:1935/live' ./bin/twitch-stream --terminal"
echo "  3. Watch: http://$REMOTE_HOST:8090/?key=mystream"
echo ""
echo "Logs: ssh $REMOTE_HOST 'cd $REMOTE_PATH && docker compose logs -f'"
echo "============================================================"
