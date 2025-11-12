#!/bin/bash
#
# 生成开发环境自签名 SSL 证书
# 用途: 开发和测试环境的 HTTPS 支持
# 注意: 生产环境请使用 Let's Encrypt 或购买的证书
#

set -e

# 颜色输出
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo -e "${GREEN}========================================${NC}"
echo -e "${GREEN}  生成开发环境 SSL 自签名证书${NC}"
echo -e "${GREEN}========================================${NC}"

# 证书存储目录
CERT_DIR="../../infrastructure/podman/traefik/certs"
mkdir -p "$CERT_DIR"

# 证书配置
COUNTRY="CN"
STATE="Shanghai"
CITY="Shanghai"
ORG="Repair Development"
COMMON_NAME="localhost"
DAYS=365

echo -e "\n${YELLOW}证书信息:${NC}"
echo "  国家: $COUNTRY"
echo "  省份: $STATE"
echo "  城市: $CITY"
echo "  组织: $ORG"
echo "  域名: $COMMON_NAME"
echo "  有效期: $DAYS 天"

# 检查是否已存在证书
if [ -f "$CERT_DIR/cert.pem" ] && [ -f "$CERT_DIR/key.pem" ]; then
    echo -e "\n${YELLOW}警告: 证书已存在！${NC}"
    read -p "是否覆盖现有证书? (y/N): " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        echo "操作已取消"
        exit 0
    fi
fi

# 生成私钥
echo -e "\n${GREEN}[1/3] 生成 RSA 私钥...${NC}"
openssl genrsa -out "$CERT_DIR/key.pem" 4096

# 生成证书签名请求 (CSR)
echo -e "\n${GREEN}[2/3] 生成证书签名请求 (CSR)...${NC}"
openssl req -new -key "$CERT_DIR/key.pem" -out "$CERT_DIR/cert.csr" \
    -subj "/C=$COUNTRY/ST=$STATE/L=$CITY/O=$ORG/CN=$COMMON_NAME"

# 生成自签名证书
echo -e "\n${GREEN}[3/3] 生成自签名证书...${NC}"
openssl x509 -req -days $DAYS \
    -in "$CERT_DIR/cert.csr" \
    -signkey "$CERT_DIR/key.pem" \
    -out "$CERT_DIR/cert.pem" \
    -extfile <(printf "subjectAltName=DNS:localhost,DNS:*.localhost,IP:127.0.0.1")

# 删除 CSR 文件
rm "$CERT_DIR/cert.csr"

# 设置权限
chmod 600 "$CERT_DIR/key.pem"
chmod 644 "$CERT_DIR/cert.pem"

# 验证证书
echo -e "\n${GREEN}证书信息:${NC}"
openssl x509 -in "$CERT_DIR/cert.pem" -noout -text | grep -A 2 "Subject:"
openssl x509 -in "$CERT_DIR/cert.pem" -noout -dates

echo -e "\n${GREEN}========================================${NC}"
echo -e "${GREEN}✅ SSL 证书生成成功！${NC}"
echo -e "${GREEN}========================================${NC}"
echo -e "\n证书位置:"
echo -e "  私钥: ${YELLOW}$CERT_DIR/key.pem${NC}"
echo -e "  证书: ${YELLOW}$CERT_DIR/cert.pem${NC}"
echo -e "\n${YELLOW}⚠️  注意事项:${NC}"
echo "  1. 这是自签名证书，浏览器会显示"不安全"警告"
echo "  2. 仅用于开发环境，请勿在生产环境使用"
echo "  3. 生产环境请使用 Let's Encrypt 或购买的证书"
echo -e "\n${GREEN}信任证书（可选）:${NC}"
echo "  macOS: sudo security add-trusted-cert -d -r trustRoot -k /Library/Keychains/System.keychain $CERT_DIR/cert.pem"
echo "  Linux: sudo cp $CERT_DIR/cert.pem /usr/local/share/ca-certificates/repair.crt && sudo update-ca-certificates"
echo ""
