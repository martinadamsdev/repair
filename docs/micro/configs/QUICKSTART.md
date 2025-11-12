# Quick Start Guide

Get all services up and running in 5 minutes.

## Prerequisites

- Docker & Docker Compose
- 8GB RAM minimum
- 50GB disk space
- Basic PostgreSQL knowledge

## Step 1: Environment Setup

Create `.env` file in the project root:

```bash
# Generate secure passwords
cat > .env <<EOF
# PostgreSQL
POSTGRES_USER=postgres
POSTGRES_PASSWORD=$(openssl rand -base64 32)
DATABASE_NAME=repair_db

# Application Users
APP_USER=app_user
APP_PASSWORD=$(openssl rand -base64 32)
READ_USER=read_user
READ_PASSWORD=$(openssl rand -base64 32)
REPLICATION_PASSWORD=$(openssl rand -base64 32)

# Redis
REDIS_PASSWORD=$(openssl rand -base64 32)
REDIS_CONFIG_SECRET=$(openssl rand -hex 16)

# Grafana
GRAFANA_ADMIN_PASSWORD=$(openssl rand -base64 16)
GRAFANA_DB_PASSWORD=$(openssl rand -base64 32)
GRAFANA_SECRET_KEY=$(openssl rand -hex 32)

# WAL-G / S3
AWS_ACCESS_KEY_ID=your_access_key
AWS_SECRET_ACCESS_KEY=your_secret_key
AWS_ENDPOINT=s3.amazonaws.com
WALG_ENCRYPTION_KEY=$(openssl rand -hex 32)

# HAProxy
HAPROXY_STATS_PASSWORD=$(openssl rand -base64 16)

# Optional: Notifications
SLACK_WEBHOOK_URL=https://hooks.slack.com/services/YOUR/WEBHOOK/URL
EOF
```

**Important**: Save this file securely! You'll need these passwords.

## Step 2: Update PgBouncer Userlist

Generate MD5 hashes for PgBouncer authentication:

```bash
# Read passwords from .env
source .env

# Generate hashes and update userlist.txt
cat > docs/micro/configs/pgbouncer/userlist.txt <<EOF
"postgres" "md5$(echo -n "${POSTGRES_PASSWORD}postgres" | md5sum | awk '{print $1}')"
"${APP_USER}" "md5$(echo -n "${APP_PASSWORD}${APP_USER}" | md5sum | awk '{print $1}')"
"${READ_USER}" "md5$(echo -n "${READ_PASSWORD}${READ_USER}" | md5sum | awk '{print $1}')"
EOF

echo "PgBouncer userlist updated!"
```

## Step 3: Start Services

Start all services using Docker Compose:

```bash
# Start infrastructure services first
docker-compose up -d postgres-primary postgres-replica-1 postgres-replica-2

# Wait for PostgreSQL to be ready (30 seconds)
sleep 30

# Initialize database
docker-compose exec postgres-primary /scripts/init-db.sh

# Start remaining services
docker-compose up -d

# Check status
docker-compose ps
```

## Step 4: Verify Services

Run the health check script:

```bash
# Make script executable (if not already)
chmod +x docs/micro/configs/scripts/health-check.sh

# Run health check
./docs/micro/configs/scripts/health-check.sh
```

Expected output:
```
[PASS] PostgreSQL Primary is running
[PASS] PostgreSQL has 2 active replicas
[PASS] postgres-replica-1 is running
[PASS] postgres-replica-2 is running
[PASS] PgBouncer is running
[PASS] HAProxy is running
[PASS] Redis Master is running
[PASS] Redis Sentinel is running
[PASS] Traefik is running
[PASS] Prometheus is running
[PASS] Grafana is running
========================================
All checks passed!
========================================
```

## Step 5: Access Services

### Grafana Dashboard
```bash
# Open Grafana
open http://localhost:3000

# Login credentials
Username: admin
Password: (check GRAFANA_ADMIN_PASSWORD in .env)

# Navigate to: Dashboards → PostgreSQL Monitoring
```

### Prometheus
```bash
# Open Prometheus
open http://localhost:9090

# Check targets: Status → Targets
# All targets should be "UP"
```

### HAProxy Statistics
```bash
# Open HAProxy stats
open http://localhost:8404/stats

# Check backend status
# All servers should be "UP"
```

### Traefik Dashboard
```bash
# Open Traefik dashboard
open http://localhost:8080

# Check routers and services
```

## Step 6: Test Database Connections

### Test Primary (Write)
```bash
# Connect via HAProxy (write port)
docker-compose exec postgres-primary psql -h haproxy -p 5432 -U postgres -d repair_db

# Test write
CREATE TABLE test (id SERIAL PRIMARY KEY, name TEXT);
INSERT INTO test (name) VALUES ('test');
SELECT * FROM test;
```

### Test Replica (Read)
```bash
# Connect via HAProxy (read port)
docker-compose exec postgres-primary psql -h haproxy -p 5433 -U postgres -d repair_db

# Test read
SELECT * FROM test;

# Verify it's a replica
SELECT pg_is_in_recovery();  -- Should return 't' (true)
```

### Test PgBouncer (Connection Pooling)
```bash
# Connect via PgBouncer
docker-compose exec postgres-primary psql -h pgbouncer -p 6432 -U app_user -d repair_db

# Check pool status (admin console)
docker-compose exec postgres-primary psql -h pgbouncer -p 6432 -U postgres -d pgbouncer -c "SHOW POOLS;"
```

## Step 7: Test Backup

Create your first backup:

```bash
# Run backup script
docker-compose exec postgres-primary /usr/local/bin/backup.sh --full

# Check backup log
docker-compose exec postgres-primary tail -f /var/log/wal-g/backup.log

# List backups
docker-compose exec postgres-primary wal-g backup-list
```

## Step 8: Test API

If you have API services running:

```bash
# Test API health endpoint
curl http://localhost:3000/health

# Via Traefik (if configured)
curl -H "Host: api.repair.local" http://localhost/health
```

## Common Issues & Solutions

### PostgreSQL Won't Start

```bash
# Check logs
docker-compose logs postgres-primary

# Verify permissions
docker-compose exec postgres-primary ls -la /var/lib/postgresql/data

# Check disk space
df -h
```

### Replication Not Working

```bash
# Check replication status
docker-compose exec postgres-primary psql -U postgres -c "SELECT * FROM pg_stat_replication;"

# Check replica logs
docker-compose logs postgres-replica-1

# Verify replication user
docker-compose exec postgres-primary psql -U postgres -c "\du"
```

### PgBouncer Connection Failed

```bash
# Check PgBouncer logs
docker-compose logs pgbouncer

# Verify userlist.txt
docker-compose exec pgbouncer cat /etc/pgbouncer/userlist.txt

# Test manual connection
docker-compose exec pgbouncer psql -h postgres-primary -U postgres
```

### HAProxy Shows Backend Down

```bash
# Check HAProxy logs
docker-compose logs haproxy

# Test backend manually
docker-compose exec haproxy pg_isready -h postgres-primary

# Reload HAProxy config
docker-compose restart haproxy
```

### Grafana Can't Connect to Prometheus

```bash
# Check Prometheus
curl http://localhost:9090/-/healthy

# Check Grafana datasource config
docker-compose exec grafana cat /etc/grafana/provisioning/datasources/prometheus.yml

# Restart Grafana
docker-compose restart grafana
```

## Next Steps

1. **Configure Domain Names**: Update Traefik configuration with your actual domains
2. **Enable SSL**: Configure Let's Encrypt in Traefik for production
3. **Set Up Alerts**: Configure Alertmanager for notifications
4. **Create Dashboards**: Add custom Grafana dashboards for your application
5. **Test Failover**: Test Redis Sentinel and PostgreSQL failover
6. **Schedule Backups**: Verify cron jobs are running
7. **Document**: Document your specific configuration changes

## Production Checklist

Before deploying to production:

- [ ] Change all default passwords
- [ ] Enable SSL/TLS everywhere
- [ ] Configure firewall rules
- [ ] Set up monitoring alerts
- [ ] Test backup and restore procedures
- [ ] Configure log rotation
- [ ] Set resource limits (CPU, memory)
- [ ] Enable audit logging
- [ ] Configure rate limiting
- [ ] Set up health monitoring
- [ ] Document disaster recovery procedures
- [ ] Test failover scenarios
- [ ] Configure automated backups
- [ ] Set up centralized logging
- [ ] Review security settings

## Useful Commands

```bash
# View all logs
docker-compose logs -f

# View specific service logs
docker-compose logs -f postgres-primary

# Restart all services
docker-compose restart

# Restart specific service
docker-compose restart haproxy

# Stop all services
docker-compose down

# Stop and remove volumes (DANGER: deletes data)
docker-compose down -v

# Check service status
docker-compose ps

# Execute command in container
docker-compose exec postgres-primary bash

# View resource usage
docker stats
```

## Monitoring Dashboard URLs

Save these bookmarks:

- **Grafana**: http://localhost:3000
- **Prometheus**: http://localhost:9090
- **HAProxy Stats**: http://localhost:8404/stats
- **Traefik Dashboard**: http://localhost:8080
- **Alertmanager** (if enabled): http://localhost:9093

## Getting Help

If you encounter issues:

1. Check the logs: `docker-compose logs <service-name>`
2. Run health checks: `./scripts/health-check.sh`
3. Review configuration files in `docs/micro/configs/`
4. Check the main README: `docs/micro/configs/README.md`
5. Consult service documentation (links in README)

## Quick Reference

| Service | Port | Purpose | URL |
|---------|------|---------|-----|
| PostgreSQL (Write) | 5432 | Primary database | postgres://haproxy:5432 |
| PostgreSQL (Read) | 5433 | Read replicas | postgres://haproxy:5433 |
| PgBouncer | 6432 | Connection pool | postgres://pgbouncer:6432 |
| HAProxy Stats | 8404 | Load balancer stats | http://localhost:8404/stats |
| Redis Master | 6379 | Cache master | redis://redis-master:6379 |
| Redis Sentinel | 26379 | HA monitoring | redis://redis-sentinel:26379 |
| Traefik | 80/443 | API Gateway | http://localhost |
| Traefik Dashboard | 8080 | Dashboard | http://localhost:8080 |
| Prometheus | 9090 | Metrics | http://localhost:9090 |
| Grafana | 3000 | Dashboards | http://localhost:3000 |

---

**That's it!** You now have a production-grade microservices infrastructure running.

For detailed configuration and troubleshooting, see [README.md](README.md).
