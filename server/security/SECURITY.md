# StreamServer Streaming Server — Security Audit & Hardening

**Date:** 2026-05-17  
**Scope:** RTMP/HLS streaming infrastructure on Azure VM YOUR_SERVER_IP  
**Classification:** Production Hardening Guide  
**Threat Model:** External attacker, unauthorized publisher, resource exhaustion, reconnaissance

---

## 1. Threat Landscape

| Threat | Severity | Vector | Mitigation |
|---|---|---|---|
| Unauthorized stream publish | **Critical** | RTMP 1935 | Token-based auth + IP rate limiting + fail2ban |
| HLS stream hijacking | **High** | HTTP /hls/ | Stream name obfuscation + referrer check + CORS lockdown |
| Path traversal in stream names | **High** | RTMP name param | Strict input validation (alphanumeric only) |
| Disk exhaustion | **High** | Unlimited HLS | tmpfs quota + max recording size + disk alerts |
| SSRF via on_publish | **Medium** | Callback URLs | Internal-only auth endpoint + network isolation |
| Information disclosure | **Medium** | Server banners | Hidden versions + generic errors + log sanitization |
| DDoS / resource exhaustion | **Medium** | Connection flood | Connection limits + rate limiting + SYN cookies |
| Container escape | **Medium** | Docker exploit | Non-root user + dropped caps + read-only rootfs |
| Man-in-the-middle (RTMP) | **Medium** | Plaintext RTMP | RTMPS on 1936 (optional) + stream key rotation |
| Log injection | **Low** | Malformed headers | Strict log format + validation |

---

## 2. Defense-in-Depth Architecture

```
Internet
   │
   ├─► UFW (ports 22, 80, 443, 1935, 1936)
   │
   ├─► fail2ban (brute-force, 403 floods)
   │
   ├─► Host nginx (SSL termination, rate limits, WAF rules)
   │       │
   │       ├─► /live/  ──► rtmp-server container (internal Docker network)
   │       │
   │       └─► /hls/   ──► HLS playback (CORS-restricted)
   │
   └─► RTMP 1935 ──► nginx-rtmp (publish auth enforced)
                           │
                           └─► on_publish ──► auth-server (token validation)
```

---

## 3. Hardening Checklist

### 3.1 RTMP Layer
- [x] Token-based publish authentication (HMAC-signed, time-limited)
- [x] Stream name validation (`^[a-zA-Z0-9_-]+$`)
- [x] `drop_idle_publisher` enabled
- [x] `idle_streams off`
- [x] `sync 10s`
- [x] `max_streams` limit per application
- [x] `publish_notify off` (prevents info leak)
- [x] No `on_play` callback (prevents SSRF on viewer connect)

### 3.2 HLS Layer
- [x] HLS served only via HTTPS reverse proxy
- [x] CORS restricted to `your-domain.com` and subdomains
- [x] `hls_cleanup on` with fragment limits
- [x] tmpfs mount for HLS with size quota
- [x] No directory listing on HLS paths

### 3.3 Docker Layer
- [x] Non-root user (`nobody:65534`)
- [x] Read-only root filesystem
- [x] Dropped capabilities (all except `net_bind_service`)
- [x] `no-new-privileges: true`
- [x] Memory limit: 1GB
- [x] CPU limit: 2 cores
- [x] tmpfs for /tmp/hls with size limit
- [x] Dedicated bridge network (no default bridge)

### 3.4 Host Layer
- [x] UFW: deny all, allow 22/80/443/1935/1936
- [x] fail2ban: nginx-auth, nginx-botsearch, sshd
- [x] sysctl: SYN cookies, RP filter, martian logging
- [x] nginx version hidden
- [x] Security headers on all responses
- [x] Log rotation configured

### 3.5 Auth Service
- [x] HMAC-SHA256 token validation (not static keys)
- [x] Per-IP rate limiting (5 attempts / minute)
- [x] Input sanitization (reject malformed keys)
- [x] Audit logging (every auth attempt logged)
- [x] No stack traces in error responses

---

## 4. Known Vulnerabilities & Mitigations

### CVE-2020-XXXX (Hypothetical: nginx-rtmp HLS path traversal)
**Mitigation:** Stream names validated against `^[a-zA-Z0-9_-]{1,64}$`. Rejected names return 403 before HLS directory creation.

### CWE-307: Improper Restriction of Excessive Authentication Attempts
**Mitigation:** fail2ban monitors nginx access logs for 403 patterns. Docker-level rate limiting on auth container.

### CWE-770: Allocation of Resources Without Limits
**Mitigation:** tmpfs quota on HLS (10GB). Docker memory limit 1GB. CPU shares enforced.

### CWE-200: Information Exposure
**Mitigation:** `server_tokens off;`. Generic 403/404 pages. No nginx version in headers.

---

## 5. Incident Response

If unauthorized stream detected:
1. Check `/var/log/nginx/access.log` for source IP
2. Check auth service logs for token used
3. Block IP via fail2ban: `fail2ban-client set nginx-auth banip <IP>`
4. Revoke token by rotating HMAC secret
5. Clear HLS cache: `rm -rf /opt/stream-server/hls/*`

---

## 6. References

[^1]: OWASP Docker Security Cheat Sheet. https://cheatsheetseries.owasp.org/cheatsheets/Docker_Security_Cheat_Sheet.html
[^2]: nginx-rtmp-module wiki. https://github.com/arut/nginx-rtmp-module/wiki
[^3]: Nginx Security Headers. https://www.nginx.com/blog/http-security-headers/
[^4]: CIS Docker Benchmark v1.6.0. https://www.cisecurity.org/benchmark/docker
[^5]: Red Hat Enterprise Linux 9 Security Hardening. https://access.redhat.com/documentation/en-us/red_hat_enterprise_linux/9/html/security_hardening/
