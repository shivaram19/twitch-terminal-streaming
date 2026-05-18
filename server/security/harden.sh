#!/bin/bash
#
# harden.sh — Security hardening script for StreamServer streaming server
# Run as root on the production host (production-host YOUR_SERVER_IP)
#

set -euo pipefail

echo "============================================================"
echo "StreamServer Streaming Server — Security Hardening"
echo "============================================================"

# 1. UFW Firewall --------------------------------------------------------------
echo "[1/6] Configuring UFW firewall..."
ufw --force reset
ufw default deny incoming
ufw default allow outgoing
ufw allow 22/tcp comment 'SSH'
ufw allow 80/tcp comment 'HTTP'
ufw allow 443/tcp comment 'HTTPS'
ufw allow 1935/tcp comment 'RTMP ingest'
# ufw allow 1936/tcp comment 'RTMPS (optional)'
ufw --force enable
ufw status numbered
echo "      OK"

# 2. sysctl Network Hardening --------------------------------------------------
echo "[2/6] Applying sysctl network hardening..."
cat <<EOF > /etc/sysctl.d/99-stream-security.conf
# SYN flood protection
net.ipv4.tcp_syncookies = 1
net.ipv4.tcp_max_syn_backlog = 2048
net.ipv4.tcp_synack_retries = 2
net.ipv4.tcp_syn_retries = 5

# IP spoofing protection
net.ipv4.conf.all.rp_filter = 1
net.ipv4.conf.default.rp_filter = 1

# Ignore ICMP redirects
net.ipv4.conf.all.accept_redirects = 0
net.ipv4.conf.default.accept_redirects = 0
net.ipv4.conf.all.send_redirects = 0

# Ignore source routed packets
net.ipv4.conf.all.accept_source_route = 0

# Log martian packets
net.ipv4.conf.all.log_martians = 1

# Disable IPv6 if not needed (optional)
# net.ipv6.conf.all.disable_ipv6 = 1
EOF
sysctl --system
echo "      OK"

# 3. fail2ban ------------------------------------------------------------------
echo "[3/6] Installing and configuring fail2ban..."
apt-get update -qq && apt-get install -y -qq fail2ban

cp security/fail2ban/jail.local /etc/fail2ban/jail.d/stream-server.conf
cp security/fail2ban/nginx-auth.conf /etc/fail2ban/filter.d/nginx-auth.conf

systemctl restart fail2ban
systemctl enable fail2ban
fail2ban-client status
echo "      OK"

# 4. Docker Security -----------------------------------------------------------
echo "[4/6] Docker security baseline..."
# Ensure Docker daemon is configured securely
cat <<EOF > /etc/docker/daemon.json
{
  "userns-remap": "default",
  "live-restore": true,
  "no-new-privileges": true,
  "log-driver": "json-file",
  "log-opts": {
    "max-size": "10m",
    "max-file": "3"
  }
}
EOF
systemctl restart docker
echo "      OK"

# 5. Log Rotation --------------------------------------------------------------
echo "[5/6] Configuring log rotation..."
cat <<EOF > /etc/logrotate.d/stream-server
/var/lib/docker/containers/*/*.log {
    rotate 7
    daily
    compress
    missingok
    delaycompress
    copytruncate
}
EOF
echo "      OK"

# 6. File Permissions ----------------------------------------------------------
echo "[6/6] Setting file permissions..."
chmod 600 secrets/hmac_secret.txt
chmod 600 auth/keys.txt
chown -R root:root secrets/
chmod 755 security/harden.sh
echo "      OK"

echo ""
echo "============================================================"
echo "Hardening complete. Review the following:"
echo "  - UFW: ufw status verbose"
echo "  - fail2ban: fail2ban-client status"
echo "  - Docker: docker info | grep -i security"
echo "  - Logs: tail -f /var/log/fail2ban.log"
echo "============================================================"
