# 09 - SSL/TLS 配置指南

> **主题**: HTTPS 证书配置与安全通信
> **难度**: ⭐⭐⭐☆☆
> **预计阅读**: 15 分钟

---

## 目录

1. [SSL/TLS 原理](#ssltls-原理)
2. [证书类型](#证书类型)
3. [Traefik 自动证书](#traefik-自动证书)
4. [Let's Encrypt 配置](#lets-encrypt-配置)
5. [自签名证书生成](#自签名证书生成)
6. [证书续期策略](#证书续期策略)
7. [HTTPS 重定向](#https-重定向)
8. [TLS 版本与密码套件](#tls-版本与密码套件)
9. [HSTS 配置](#hsts-配置)
10. [证书验证](#证书验证)
11. [常见问题排查](#常见问题排查)

---

## SSL/TLS 原理

### 什么是 SSL/TLS？

**SSL** (Secure Sockets Layer) 和 **TLS** (Transport Layer Security) 是加密协议，用于保护网络通信安全。

- **SSL**: 旧版协议（已废弃，存在安全漏洞）
- **TLS**: SSL 的继任者，当前标准（TLS 1.2/1.3）

### TLS 握手流程

```
客户端                                    服务器
  |                                        |
  |--- ClientHello ----------------------->|
  |    (支持的 TLS 版本、加密套件)           |
  |                                        |
  |<-- ServerHello ----------------------- |
  |    (选择的 TLS 版本、证书)               |
  |                                        |
  |--- 验证证书 --------------------------->|
  |    (检查 CA 签名、域名、有效期)           |
  |                                        |
  |<-- 密钥交换 -------------------------- |
  |    (DH/ECDH 生成会话密钥)               |
  |                                        |
  |=== 加密通信开始 ======================|
```

### 为什么需要 HTTPS？

1. **数据加密**: 防止中间人窃听（如 WiFi 嗅探）
2. **身份验证**: 确认服务器真实性（防止钓鱼）
3. **数据完整性**: 防止传输篡改
4. **SEO 优势**: Google 优先索引 HTTPS 网站
5. **浏览器信任**: 避免"不安全"警告

---

## 证书类型

### 1. 自签名证书（Self-Signed）

**优点**:
- 免费
- 快速生成
- 适合开发/测试环境

**缺点**:
- 浏览器不信任（需手动添加例外）
- 无法用于生产环境

**使用场景**:
```bash
# 开发环境
http://localhost:3000 → 无 HTTPS
https://localhost:3000 → 自签名证书（浏览器警告）
```

### 2. Let's Encrypt 证书

**优点**:
- 完全免费
- 自动续期
- 浏览器信任
- 支持通配符证书（*.example.com）

**缺点**:
- 需要公网域名
- 证书有效期仅 90 天（需自动续期）
- 有申请频率限制

**使用场景**:
```bash
# 生产环境（推荐）
https://api.example.com
https://auth.example.com
```

### 3. 商业证书（Paid SSL）

**优点**:
- 更长有效期（1-2 年）
- 提供保险赔付
- 专业技术支持
- EV 证书显示公司名称

**缺点**:
- 需要付费（$50-$500+/年）
- 手动续期流程复杂

**证书类型**:
- **DV** (Domain Validation): 基础验证，仅验证域名所有权
- **OV** (Organization Validation): 验证组织身份
- **EV** (Extended Validation): 最高级别，浏览器显示公司名

---

## Traefik 自动证书

### Traefik 证书管理特性

Traefik 是现代化的反向代理，内置 **ACME** 协议支持，可自动：
- 申请 SSL 证书
- 自动续期（到期前 30 天）
- 多域名证书管理
- HTTP-01/DNS-01 验证

### 基础配置文件

**`traefik.yml`** (静态配置):

```yaml
# API 和仪表板
api:
  dashboard: true
  insecure: false  # 禁用非 HTTPS 访问

# 入口点
entryPoints:
  web:
    address: ":80"
    # HTTP 自动重定向到 HTTPS
    http:
      redirections:
        entryPoint:
          to: websecure
          scheme: https
          permanent: true

  websecure:
    address: ":443"
    http:
      tls:
        certResolver: letsencrypt
        domains:
          - main: example.com
            sans:
              - "*.example.com"  # 通配符域名

# Let's Encrypt 证书解析器
certificatesResolvers:
  letsencrypt:
    acme:
      email: admin@example.com  # 用于接收续期通知
      storage: /letsencrypt/acme.json  # 证书存储路径
      caServer: https://acme-v02.api.letsencrypt.org/directory  # 生产环境

      # HTTP-01 验证（推荐用于单域名）
      httpChallenge:
        entryPoint: web

      # DNS-01 验证（用于通配符域名）
      # dnsChallenge:
      #   provider: cloudflare
      #   delayBeforeCheck: 0

# Podman/Docker Provider
providers:
  docker:
    endpoint: "unix:///var/run/docker.sock"  # Docker
    # endpoint: "unix:///run/podman/podman.sock"  # Podman
    exposedByDefault: false  # 仅暴露带标签的服务
    network: repair_network

  file:
    directory: /etc/traefik/dynamic
    watch: true
```

### 动态配置文件

**`dynamic/tls.yml`**:

```yaml
# TLS 选项
tls:
  options:
    default:
      minVersion: VersionTLS12
      maxVersion: VersionTLS13
      cipherSuites:
        - TLS_ECDHE_RSA_WITH_AES_128_GCM_SHA256
        - TLS_ECDHE_RSA_WITH_AES_256_GCM_SHA384
        - TLS_ECDHE_ECDSA_WITH_AES_128_GCM_SHA256
        - TLS_ECDHE_ECDSA_WITH_AES_256_GCM_SHA384
        - TLS_ECDHE_RSA_WITH_CHACHA20_POLY1305
        - TLS_ECDHE_ECDSA_WITH_CHACHA20_POLY1305
      curvePreferences:
        - CurveP521
        - CurveP384
      sniStrict: true

    # 高安全性配置（仅 TLS 1.3）
    modern:
      minVersion: VersionTLS13

# 中间件
http:
  middlewares:
    # 安全头
    security-headers:
      headers:
        sslRedirect: true
        stsSeconds: 31536000  # HSTS: 1 年
        stsIncludeSubdomains: true
        stsPreload: true
        forceSTSHeader: true
        frameDeny: true
        contentTypeNosniff: true
        browserXssFilter: true
        referrerPolicy: "strict-origin-when-cross-origin"
        permissionsPolicy: "geolocation=(), microphone=(), camera=()"

    # 速率限制
    rate-limit:
      rateLimit:
        average: 100
        burst: 50
```

### Podman Compose 配置

**`docker-compose.yml`**:

```yaml
services:
  traefik:
    image: docker.io/traefik:v3.0
    container_name: traefik
    restart: unless-stopped
    ports:
      - "80:80"      # HTTP
      - "443:443"    # HTTPS
      - "8080:8080"  # Dashboard (可选)
    volumes:
      - ./traefik.yml:/etc/traefik/traefik.yml:ro
      - ./dynamic:/etc/traefik/dynamic:ro
      - ./letsencrypt:/letsencrypt  # 证书存储（持久化）
      - /var/run/docker.sock:/var/run/docker.sock:ro  # Docker
      # - /run/podman/podman.sock:/var/run/docker.sock:ro  # Podman
    environment:
      # DNS 验证环境变量（可选）
      - CLOUDFLARE_EMAIL=${CLOUDFLARE_EMAIL}
      - CLOUDFLARE_API_KEY=${CLOUDFLARE_API_KEY}
    networks:
      - repair_network
    labels:
      # Traefik 自身的路由（Dashboard）
      - "traefik.enable=true"
      - "traefik.http.routers.dashboard.rule=Host(`traefik.example.com`)"
      - "traefik.http.routers.dashboard.service=api@internal"
      - "traefik.http.routers.dashboard.entrypoints=websecure"
      - "traefik.http.routers.dashboard.tls.certresolver=letsencrypt"
      - "traefik.http.routers.dashboard.middlewares=security-headers@file"

  # 示例：Gateway 服务
  gateway:
    image: oven/bun:latest
    container_name: gateway
    restart: unless-stopped
    working_dir: /app
    command: bun run start
    volumes:
      - ./apps/gateway:/app
    networks:
      - repair_network
    labels:
      - "traefik.enable=true"
      - "traefik.http.routers.gateway.rule=Host(`api.example.com`)"
      - "traefik.http.routers.gateway.entrypoints=websecure"
      - "traefik.http.routers.gateway.tls.certresolver=letsencrypt"
      - "traefik.http.routers.gateway.middlewares=security-headers@file,rate-limit@file"
      - "traefik.http.services.gateway.loadbalancer.server.port=3000"

networks:
  repair_network:
    driver: bridge
```

---

## Let's Encrypt 配置

### HTTP-01 验证（推荐）

**工作原理**:
1. Let's Encrypt 发送验证请求到 `http://example.com/.well-known/acme-challenge/TOKEN`
2. Traefik 自动响应验证
3. 验证通过后颁发证书

**配置要求**:
- 域名必须解析到服务器公网 IP
- 端口 80 必须开放
- 无需 DNS API 访问权限

**示例配置**:

```yaml
certificatesResolvers:
  letsencrypt:
    acme:
      email: admin@example.com
      storage: /letsencrypt/acme.json
      httpChallenge:
        entryPoint: web  # 使用 80 端口入口
```

### DNS-01 验证（通配符证书）

**工作原理**:
1. Let's Encrypt 要求创建 DNS TXT 记录
2. Traefik 通过 DNS API 自动创建记录
3. 验证通过后颁发通配符证书

**支持的 DNS 提供商**:
- Cloudflare
- AWS Route53
- Google Cloud DNS
- Alibaba Cloud DNS
- DNSPod

**Cloudflare 示例**:

```yaml
certificatesResolvers:
  letsencrypt:
    acme:
      email: admin@example.com
      storage: /letsencrypt/acme.json
      dnsChallenge:
        provider: cloudflare
        delayBeforeCheck: 30  # 等待 DNS 传播（秒）
        resolvers:
          - "1.1.1.1:53"
          - "8.8.8.8:53"
```

**环境变量**:

```bash
# .env
CLOUDFLARE_EMAIL=admin@example.com
CLOUDFLARE_API_KEY=your-api-key

# 或使用 API Token（推荐）
CLOUDFLARE_DNS_API_TOKEN=your-dns-api-token
CLOUDFLARE_ZONE_API_TOKEN=your-zone-api-token
```

### 生产环境 vs 测试环境

**测试环境**（避免速率限制）:

```yaml
certificatesResolvers:
  letsencrypt:
    acme:
      caServer: https://acme-staging-v02.api.letsencrypt.org/directory  # 测试服务器
      email: admin@example.com
      storage: /letsencrypt/acme.json
```

**生产环境**:

```yaml
certificatesResolvers:
  letsencrypt:
    acme:
      caServer: https://acme-v02.api.letsencrypt.org/directory  # 生产服务器
      email: admin@example.com
      storage: /letsencrypt/acme.json
```

**Let's Encrypt 速率限制**:
- 每个域名每周最多 50 个证书
- 每个账户每 3 小时最多 300 个待处理授权
- 每个 IP 每 3 小时最多 10 次失败验证

---

## 自签名证书生成

### 开发环境快速生成

**脚本**: `generate-ssl-dev.sh`

```bash
#!/bin/bash
set -e

# 配置
DOMAIN="localhost"
DAYS=365
CERT_DIR="./certs"

mkdir -p "$CERT_DIR"

echo "Generating self-signed certificate for $DOMAIN..."

# 生成私钥
openssl genrsa -out "$CERT_DIR/privkey.pem" 2048

# 生成证书签名请求（CSR）
openssl req -new -key "$CERT_DIR/privkey.pem" -out "$CERT_DIR/cert.csr" \
  -subj "/C=CN/ST=Beijing/L=Beijing/O=Repair Dev/OU=IT/CN=$DOMAIN"

# 生成自签名证书
openssl x509 -req -days $DAYS \
  -in "$CERT_DIR/cert.csr" \
  -signkey "$CERT_DIR/privkey.pem" \
  -out "$CERT_DIR/fullchain.pem" \
  -extfile <(printf "subjectAltName=DNS:$DOMAIN,DNS:*.$DOMAIN,IP:127.0.0.1")

# 清理临时文件
rm "$CERT_DIR/cert.csr"

echo "✅ Certificate generated:"
echo "   - Private Key: $CERT_DIR/privkey.pem"
echo "   - Certificate: $CERT_DIR/fullchain.pem"
echo "   - Valid for: $DAYS days"

# 显示证书信息
openssl x509 -in "$CERT_DIR/fullchain.pem" -text -noout | grep -E "Subject:|Not Before|Not After|DNS:"
```

### 使用自签名证书

**Traefik 配置**:

```yaml
# traefik.yml
entryPoints:
  websecure:
    address: ":443"
    http:
      tls:
        certificates:
          - certFile: /certs/fullchain.pem
            keyFile: /certs/privkey.pem

# docker-compose.yml
services:
  traefik:
    volumes:
      - ./certs:/certs:ro  # 挂载证书目录
```

### 信任自签名证书（macOS）

```bash
# 添加到系统钥匙串
sudo security add-trusted-cert -d -r trustRoot \
  -k /Library/Keychains/System.keychain \
  ./certs/fullchain.pem

# 验证
security find-certificate -c "localhost" -a
```

### 信任自签名证书（Linux）

```bash
# Ubuntu/Debian
sudo cp ./certs/fullchain.pem /usr/local/share/ca-certificates/repair-dev.crt
sudo update-ca-certificates

# CentOS/RHEL
sudo cp ./certs/fullchain.pem /etc/pki/ca-trust/source/anchors/
sudo update-ca-trust
```

---

## 证书续期策略

### Traefik 自动续期

Traefik 默认在证书到期前 30 天自动续期，无需手动干预。

**监控续期**:

```bash
# 查看证书存储文件
cat ./letsencrypt/acme.json | jq '.letsencrypt.Certificates[] | {domain: .domain.main, notAfter}'

# Traefik 日志
podman logs traefik 2>&1 | grep -i "renew\|certificate"
```

### 手动触发续期

```bash
# 删除证书（Traefik 会自动重新申请）
rm ./letsencrypt/acme.json
podman restart traefik

# 或使用 certbot（独立工具）
certbot renew --dry-run  # 测试续期
certbot renew            # 执行续期
```

### 证书过期告警

**Prometheus 规则**:

```yaml
# prometheus/rules/ssl.yml
groups:
  - name: ssl_expiry
    interval: 1h
    rules:
      - alert: SSLCertificateExpiringSoon
        expr: (probe_ssl_earliest_cert_expiry - time()) / 86400 < 30
        for: 1h
        labels:
          severity: warning
        annotations:
          summary: "SSL certificate expiring in {{ $value }} days"
          description: "Certificate for {{ $labels.instance }} expires in {{ $value }} days"
```

**Grafana 仪表板**:

```json
{
  "title": "SSL Certificate Expiry",
  "targets": [
    {
      "expr": "(probe_ssl_earliest_cert_expiry - time()) / 86400"
    }
  ],
  "alert": {
    "conditions": [
      {
        "evaluator": { "params": [30], "type": "lt" }
      }
    ]
  }
}
```

---

## HTTPS 重定向

### Traefik 全局重定向

**方法 1**: 入口点级别

```yaml
entryPoints:
  web:
    address: ":80"
    http:
      redirections:
        entryPoint:
          to: websecure
          scheme: https
          permanent: true  # 301 永久重定向
```

**方法 2**: 中间件级别

```yaml
http:
  middlewares:
    https-redirect:
      redirectScheme:
        scheme: https
        permanent: true

  routers:
    api-http:
      rule: "Host(`api.example.com`)"
      entryPoints:
        - web
      middlewares:
        - https-redirect
      service: api
```

### Nginx 重定向

```nginx
server {
    listen 80;
    server_name api.example.com;

    # 重定向到 HTTPS
    return 301 https://$server_name$request_uri;
}

server {
    listen 443 ssl http2;
    server_name api.example.com;

    ssl_certificate /etc/ssl/fullchain.pem;
    ssl_certificate_key /etc/ssl/privkey.pem;

    # 应用配置...
}
```

---

## TLS 版本与密码套件

### 推荐配置（现代浏览器）

```yaml
tls:
  options:
    modern:
      minVersion: VersionTLS12
      maxVersion: VersionTLS13
      cipherSuites:
        # TLS 1.3 (自动支持)
        - TLS_AES_128_GCM_SHA256
        - TLS_AES_256_GCM_SHA384
        - TLS_CHACHA20_POLY1305_SHA256

        # TLS 1.2 (后备)
        - TLS_ECDHE_ECDSA_WITH_AES_128_GCM_SHA256
        - TLS_ECDHE_RSA_WITH_AES_128_GCM_SHA256
        - TLS_ECDHE_ECDSA_WITH_AES_256_GCM_SHA384
        - TLS_ECDHE_RSA_WITH_AES_256_GCM_SHA384
        - TLS_ECDHE_ECDSA_WITH_CHACHA20_POLY1305
        - TLS_ECDHE_RSA_WITH_CHACHA20_POLY1305

      curvePreferences:
        - CurveP256
        - X25519

      sniStrict: true
      preferServerCipherSuites: true
```

### 兼容性配置（旧客户端）

```yaml
tls:
  options:
    intermediate:
      minVersion: VersionTLS12
      cipherSuites:
        - TLS_ECDHE_ECDSA_WITH_AES_128_GCM_SHA256
        - TLS_ECDHE_RSA_WITH_AES_128_GCM_SHA256
        - TLS_ECDHE_ECDSA_WITH_AES_256_GCM_SHA384
        - TLS_ECDHE_RSA_WITH_AES_256_GCM_SHA384
        - TLS_ECDHE_ECDSA_WITH_CHACHA20_POLY1305
        - TLS_ECDHE_RSA_WITH_CHACHA20_POLY1305
        - TLS_ECDHE_RSA_WITH_AES_128_CBC_SHA256
        - TLS_ECDHE_RSA_WITH_AES_128_CBC_SHA
        - TLS_ECDHE_RSA_WITH_AES_256_CBC_SHA
```

### 安全性对比

| 配置 | TLS 版本 | 兼容性 | 安全性 | 推荐场景 |
|------|---------|--------|--------|---------|
| **Modern** | TLS 1.3/1.2 | 现代浏览器 | ⭐⭐⭐⭐⭐ | API/SPA |
| **Intermediate** | TLS 1.2+ | 99%+ 客户端 | ⭐⭐⭐⭐☆ | 生产环境 |
| **Old** | TLS 1.0+ | 旧客户端 | ⭐⭐☆☆☆ | 遗留系统 |

---

## HSTS 配置

### 什么是 HSTS？

**HTTP Strict Transport Security** - 强制浏览器仅通过 HTTPS 访问网站。

### Traefik 中间件配置

```yaml
http:
  middlewares:
    hsts:
      headers:
        stsSeconds: 31536000  # 1 年
        stsIncludeSubdomains: true
        stsPreload: true
        forceSTSHeader: true

  routers:
    api:
      middlewares:
        - hsts
```

### 响应头示例

```http
Strict-Transport-Security: max-age=31536000; includeSubDomains; preload
```

### HSTS Preload List

**提交到浏览器预加载列表**:
1. 访问 https://hstspreload.org/
2. 确保满足条件：
   - HTTPS 正常工作
   - 重定向 HTTP → HTTPS
   - `max-age` ≥ 31536000（1 年）
   - `includeSubDomains` 指令
   - `preload` 指令
3. 提交域名

**注意**: 提交后很难撤销，需谨慎！

---

## 证书验证

### 命令行工具

**OpenSSL**:

```bash
# 查看证书详情
openssl s_client -connect api.example.com:443 -servername api.example.com < /dev/null | \
  openssl x509 -text -noout

# 检查证书链
openssl s_client -connect api.example.com:443 -showcerts

# 验证证书有效期
openssl s_client -connect api.example.com:443 2>/dev/null | \
  openssl x509 -noout -dates

# 检查 TLS 版本
openssl s_client -connect api.example.com:443 -tls1_2
openssl s_client -connect api.example.com:443 -tls1_3
```

**cURL**:

```bash
# 详细 TLS 握手信息
curl -v https://api.example.com 2>&1 | grep -E "SSL|TLS"

# 检查证书链
curl --insecure -v https://api.example.com 2>&1 | grep "issuer"

# 仅验证证书（不下载内容）
curl -I https://api.example.com
```

### 在线工具

1. **SSL Labs**: https://www.ssllabs.com/ssltest/
   - 全面的 SSL/TLS 配置检查
   - 评分 A+/A/B/C/F
   - 漏洞检测

2. **SSL Checker**: https://www.sslshopper.com/ssl-checker.html
   - 快速证书验证
   - 证书链检查

3. **DigiCert**: https://www.digicert.com/help/
   - 证书安装验证
   - CSR 解码

---

## 常见问题排查

### 1. 证书申请失败

**问题**: `Error obtaining certificate: acme: error: 403`

**原因**:
- 域名未解析到服务器 IP
- 端口 80 未开放
- 防火墙拦截

**解决**:

```bash
# 检查域名解析
dig +short api.example.com
nslookup api.example.com

# 检查端口开放
nc -zv api.example.com 80
telnet api.example.com 80

# 检查 Traefik 日志
podman logs traefik 2>&1 | grep -i "error\|acme"
```

### 2. 证书不受信任

**问题**: 浏览器显示 "NET::ERR_CERT_AUTHORITY_INVALID"

**原因**:
- 使用自签名证书
- 证书链不完整
- 域名不匹配

**解决**:

```bash
# 检查证书链
openssl s_client -connect localhost:443 -showcerts

# 验证域名匹配
openssl x509 -in cert.pem -text -noout | grep -A1 "Subject Alternative Name"

# 使用 Let's Encrypt（生产环境）
# 或信任自签名证书（开发环境）
```

### 3. HTTPS 重定向循环

**问题**: 无限重定向 `ERR_TOO_MANY_REDIRECTS`

**原因**:
- Traefik 和后端都配置了重定向
- `X-Forwarded-Proto` 头缺失

**解决**:

```yaml
# 移除后端应用的 HTTPS 重定向
# 仅在 Traefik 层配置

# 或添加中间件
http:
  middlewares:
    forward-headers:
      headers:
        customRequestHeaders:
          X-Forwarded-Proto: "https"
```

### 4. TLS 握手超时

**问题**: `TLS handshake timeout`

**原因**:
- 网络延迟
- 服务器资源不足
- DDoS 攻击

**解决**:

```yaml
# 增加超时时间
entryPoints:
  websecure:
    transport:
      respondingTimeouts:
        readTimeout: 30s
        writeTimeout: 30s
        idleTimeout: 120s
```

### 5. 证书未自动续期

**问题**: 证书过期但未续期

**原因**:
- `acme.json` 权限错误（需 600）
- 存储路径不持久化
- Let's Encrypt API 限流

**解决**:

```bash
# 检查权限
ls -l letsencrypt/acme.json
# 应显示: -rw------- (600)

chmod 600 letsencrypt/acme.json

# 确保持久化存储
# docker-compose.yml
volumes:
  - ./letsencrypt:/letsencrypt  # 挂载到宿主机

# 检查续期日志
podman logs traefik 2>&1 | grep -i "renew"
```

### 6. 混合内容警告

**问题**: HTTPS 页面加载 HTTP 资源被拦截

**原因**:
- HTML 中硬编码 `http://` URL
- 第三方脚本使用 HTTP

**解决**:

```html
<!-- 使用相对协议 -->
<script src="//cdn.example.com/lib.js"></script>

<!-- 或强制 HTTPS -->
<meta http-equiv="Content-Security-Policy" content="upgrade-insecure-requests">
```

---

## 完整示例配置

### 生产环境 Traefik 配置

**目录结构**:

```
infrastructure/podman/
├── docker-compose.yml
├── traefik.yml
├── dynamic/
│   ├── tls.yml
│   └── middlewares.yml
├── letsencrypt/
│   └── acme.json (自动生成)
└── certs/ (开发环境)
    ├── fullchain.pem
    └── privkey.pem
```

**`traefik.yml`**:

```yaml
api:
  dashboard: true

entryPoints:
  web:
    address: ":80"
    http:
      redirections:
        entryPoint:
          to: websecure
          scheme: https

  websecure:
    address: ":443"

certificatesResolvers:
  letsencrypt:
    acme:
      email: admin@example.com
      storage: /letsencrypt/acme.json
      httpChallenge:
        entryPoint: web

providers:
  docker:
    exposedByDefault: false
  file:
    directory: /etc/traefik/dynamic
    watch: true

log:
  level: INFO

accessLog:
  filePath: /var/log/traefik/access.log
```

**启动服务**:

```bash
# 创建必要目录
mkdir -p letsencrypt dynamic

# 设置权限
touch letsencrypt/acme.json
chmod 600 letsencrypt/acme.json

# 启动 Traefik
podman compose up -d traefik

# 查看日志
podman logs -f traefik
```

---

## 总结

### 配置检查清单

- [ ] 确定证书类型（自签名/Let's Encrypt/商业）
- [ ] 配置 Traefik ACME（生产环境）
- [ ] 生成自签名证书（开发环境）
- [ ] 配置 HTTP → HTTPS 重定向
- [ ] 设置 TLS 最低版本（TLS 1.2）
- [ ] 启用 HSTS 头
- [ ] 配置安全密码套件
- [ ] 设置证书续期监控
- [ ] 验证证书有效性
- [ ] 测试所有环境（dev/staging/prod）

### 推荐实践

1. **开发环境**: 自签名证书 + 信任本地 CA
2. **生产环境**: Let's Encrypt + Traefik 自动管理
3. **高安全场景**: 商业 EV 证书 + TLS 1.3 only
4. **监控**: Prometheus + Grafana 证书过期告警
5. **备份**: 定期备份 `acme.json` 文件

---

**下一篇**: [微服务开发指南](./10-microservices.md) →
