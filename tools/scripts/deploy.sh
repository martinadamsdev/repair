#!/bin/bash
set -e

echo "🚀 Starting deployment..."

# Colors for output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

# Deployment log file
DEPLOY_LOG="/tmp/deploy-$(date +%Y%m%d-%H%M%S).log"
exec > >(tee -a "$DEPLOY_LOG")
exec 2>&1

# Get affected projects
AFFECTED=$(npx nx print-affected --target=build --select=projects)

echo -e "${YELLOW}Affected services: ${AFFECTED}${NC}"

# Exit if nothing affected
if [ -z "$AFFECTED" ] || [ "$AFFECTED" = "" ]; then
  echo -e "${YELLOW}No services affected. Skipping deployment.${NC}"
  exit 0
fi

# Build affected services
echo "📦 Building affected services..."
if ! npx nx affected --target=build --configuration=production; then
  echo -e "${RED}Build failed. Aborting deployment.${NC}"
  exit 1
fi

# Build Docker images for affected services
echo "🐳 Building Docker images..."
if ! npx nx affected --target=docker-build; then
  echo -e "${RED}Docker build failed. Aborting deployment.${NC}"
  exit 1
fi

# Function to rollback a server
rollback_server() {
  local server=$1
  local server_num=$2
  echo -e "${YELLOW}Rolling back Server ${server_num}...${NC}"

  ssh -i "$SSH_PRIVATE_KEY" -o StrictHostKeyChecking=no user@"$server" << 'EOF'
    cd /opt/repair
    docker-compose down
    docker-compose up -d --force-recreate
EOF
}

# Function to deploy to a server
deploy_to_server() {
  local server=$1
  local server_num=$2
  local services=$3

  echo -e "${YELLOW}Deploying to Server ${server_num}...${NC}"

  if ! ssh -i "$SSH_PRIVATE_KEY" -o StrictHostKeyChecking=no user@"$server" << EOF
    cd /opt/repair
    docker-compose pull ${services}
    docker-compose up -d ${services}
EOF
  then
    echo -e "${RED}Deployment to Server ${server_num} failed.${NC}"
    return 1
  fi

  echo -e "${GREEN}Server ${server_num} deployment completed.${NC}"
  return 0
}

# Deploy to Server 1 (Gateway + Storage)
echo "🖥️  Deploying to Server 1 (Gateway & Storage)..."
if ! deploy_to_server "$SERVER_1" "1" "traefik redis minio"; then
  echo -e "${RED}Server 1 deployment failed. Aborting.${NC}"
  exit 1
fi

# Deploy to Server 2 (Business Services)
echo "🖥️  Deploying to Server 2 (Business Services)..."
if ! deploy_to_server "$SERVER_2" "2" "auth-service user-service order-service payment-service"; then
  echo -e "${RED}Server 2 deployment failed. Rolling back...${NC}"
  rollback_server "$SERVER_1" "1"
  exit 1
fi

# Deploy to Server 3 (Data & Message)
echo "🖥️  Deploying to Server 3 (Message Service)..."
if ! deploy_to_server "$SERVER_3" "3" "message-service"; then
  echo -e "${RED}Server 3 deployment failed. Rolling back...${NC}"
  rollback_server "$SERVER_2" "2"
  rollback_server "$SERVER_1" "1"
  exit 1
fi

# Health check function
check_service_health() {
  local service=$1
  local port=$2
  local max_retries=5
  local retry_count=0

  echo "Checking ${service}-service health..."

  while [ $retry_count -lt $max_retries ]; do
    STATUS=$(curl -s -o /dev/null -w "%{http_code}" "http://${SERVER_2}:${port}/health" || echo "000")

    if [ "$STATUS" -eq 200 ]; then
      echo -e "${GREEN}✓ ${service}-service is healthy${NC}"
      return 0
    fi

    retry_count=$((retry_count + 1))
    echo "Retry $retry_count/$max_retries for ${service}-service..."
    sleep 5
  done

  echo -e "${RED}✗ ${service}-service health check failed (HTTP ${STATUS})${NC}"
  return 1
}

# Health checks
echo "🏥 Running health checks..."
sleep 10

HEALTH_CHECK_FAILED=false

# Check each service
if ! check_service_health "auth" "3001"; then HEALTH_CHECK_FAILED=true; fi
if ! check_service_health "user" "3002"; then HEALTH_CHECK_FAILED=true; fi
if ! check_service_health "order" "3003"; then HEALTH_CHECK_FAILED=true; fi
if ! check_service_health "payment" "3004"; then HEALTH_CHECK_FAILED=true; fi
if ! check_service_health "message" "3005"; then HEALTH_CHECK_FAILED=true; fi

if [ "$HEALTH_CHECK_FAILED" = true ]; then
  echo -e "${RED}Health checks failed. Rolling back all servers...${NC}"
  rollback_server "$SERVER_3" "3"
  rollback_server "$SERVER_2" "2"
  rollback_server "$SERVER_1" "1"
  exit 1
fi

# Cleanup old Docker images
echo "🧹 Cleaning up old Docker images..."
for server in "$SERVER_1" "$SERVER_2" "$SERVER_3"; do
  ssh -i "$SSH_PRIVATE_KEY" -o StrictHostKeyChecking=no user@"$server" << 'EOF'
    docker image prune -a -f --filter "until=168h"
EOF
done

echo -e "${GREEN}✅ Deployment completed successfully!${NC}"
echo "Deployment log saved to: $DEPLOY_LOG"

# Send deployment notification (optional)
if [ -n "$SLACK_WEBHOOK_URL" ]; then
  curl -X POST "$SLACK_WEBHOOK_URL" \
    -H 'Content-Type: application/json' \
    -d "{\"text\":\"✅ Deployment completed successfully!\nAffected services: $AFFECTED\"}"
fi
