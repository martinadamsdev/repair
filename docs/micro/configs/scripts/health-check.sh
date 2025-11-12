#!/bin/bash
# ============================================================================
# Health Check Script
# ============================================================================
# Purpose: Comprehensive health check for all services
# Usage: ./health-check.sh [--service SERVICE_NAME]
# ============================================================================

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# Configuration
CHECK_ALL=true
SERVICE_NAME=""
TIMEOUT=5
TIMESTAMP=$(date +%Y%m%d_%H%M%S)

# Parse arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --service)
            SERVICE_NAME="$2"
            CHECK_ALL=false
            shift 2
            ;;
        --timeout)
            TIMEOUT="$2"
            shift 2
            ;;
        --help)
            echo "Usage: $0 [OPTIONS]"
            echo "Options:"
            echo "  --service NAME    Check specific service"
            echo "  --timeout SEC     Timeout for checks (default: 5)"
            echo "  --help            Show this help message"
            exit 0
            ;;
        *)
            echo "Unknown option: $1"
            exit 1
            ;;
    esac
done

# Counters
TOTAL_CHECKS=0
PASSED_CHECKS=0
FAILED_CHECKS=0

# Functions
log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[PASS]${NC} $1"
    PASSED_CHECKS=$((PASSED_CHECKS + 1))
}

log_failure() {
    echo -e "${RED}[FAIL]${NC} $1"
    FAILED_CHECKS=$((FAILED_CHECKS + 1))
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

check_service() {
    TOTAL_CHECKS=$((TOTAL_CHECKS + 1))
    "$@"
}

# PostgreSQL Health Checks
check_postgres_primary() {
    log_info "Checking PostgreSQL Primary..."

    if timeout "$TIMEOUT" pg_isready -h postgres-primary -p 5432 -U postgres &> /dev/null; then
        log_success "PostgreSQL Primary is running"

        # Check replication
        REPLICA_COUNT=$(timeout "$TIMEOUT" psql -h postgres-primary -U postgres -t -c "SELECT count(*) FROM pg_stat_replication;" 2>/dev/null | xargs)
        if [ "$REPLICA_COUNT" -gt 0 ]; then
            log_success "PostgreSQL has $REPLICA_COUNT active replicas"
        else
            log_warn "PostgreSQL has no active replicas"
        fi
    else
        log_failure "PostgreSQL Primary is not responding"
    fi
}

check_postgres_replicas() {
    log_info "Checking PostgreSQL Replicas..."

    for replica in postgres-replica-1 postgres-replica-2; do
        if timeout "$TIMEOUT" pg_isready -h "$replica" -p 5432 -U postgres &> /dev/null; then
            log_success "$replica is running"

            # Check replication lag
            LAG=$(timeout "$TIMEOUT" psql -h "$replica" -U postgres -t -c "SELECT EXTRACT(EPOCH FROM (now() - pg_last_xact_replay_timestamp()));" 2>/dev/null | xargs)
            if [ -n "$LAG" ]; then
                if (( $(echo "$LAG < 10" | bc -l) )); then
                    log_success "$replica replication lag: ${LAG}s"
                else
                    log_warn "$replica replication lag is high: ${LAG}s"
                fi
            fi
        else
            log_failure "$replica is not responding"
        fi
    done
}

# PgBouncer Health Check
check_pgbouncer() {
    log_info "Checking PgBouncer..."

    if timeout "$TIMEOUT" psql -h pgbouncer -p 6432 -U postgres -d pgbouncer -c "SHOW POOLS;" &> /dev/null; then
        log_success "PgBouncer is running"

        # Check pool status
        ACTIVE_CLIENTS=$(timeout "$TIMEOUT" psql -h pgbouncer -p 6432 -U postgres -d pgbouncer -t -c "SHOW POOLS;" 2>/dev/null | awk '{sum += $3} END {print sum}')
        log_info "PgBouncer active clients: $ACTIVE_CLIENTS"
    else
        log_failure "PgBouncer is not responding"
    fi
}

# HAProxy Health Check
check_haproxy() {
    log_info "Checking HAProxy..."

    if timeout "$TIMEOUT" curl -sf http://haproxy:8404/health &> /dev/null; then
        log_success "HAProxy is running"

        # Check backend status
        BACKEND_STATUS=$(timeout "$TIMEOUT" curl -s http://haproxy:8404/stats 2>/dev/null | grep -c "UP" || true)
        log_info "HAProxy backends UP: $BACKEND_STATUS"
    else
        log_failure "HAProxy is not responding"
    fi
}

# Redis Health Checks
check_redis() {
    log_info "Checking Redis..."

    # Check master
    if timeout "$TIMEOUT" redis-cli -h redis-master -p 6379 -a "$REDIS_PASSWORD" PING &> /dev/null; then
        log_success "Redis Master is running"

        # Check replication
        REPLICA_COUNT=$(timeout "$TIMEOUT" redis-cli -h redis-master -p 6379 -a "$REDIS_PASSWORD" INFO replication 2>/dev/null | grep "connected_slaves" | cut -d: -f2 | tr -d '\r')
        log_info "Redis connected replicas: $REPLICA_COUNT"
    else
        log_failure "Redis Master is not responding"
    fi

    # Check Sentinel
    if timeout "$TIMEOUT" redis-cli -h redis-sentinel -p 26379 PING &> /dev/null; then
        log_success "Redis Sentinel is running"
    else
        log_failure "Redis Sentinel is not responding"
    fi
}

# Traefik Health Check
check_traefik() {
    log_info "Checking Traefik..."

    if timeout "$TIMEOUT" curl -sf http://traefik:8080/ping &> /dev/null; then
        log_success "Traefik is running"
    else
        log_failure "Traefik is not responding"
    fi
}

# Prometheus Health Check
check_prometheus() {
    log_info "Checking Prometheus..."

    if timeout "$TIMEOUT" curl -sf http://prometheus:9090/-/healthy &> /dev/null; then
        log_success "Prometheus is running"

        # Check targets
        TARGETS_UP=$(timeout "$TIMEOUT" curl -s http://prometheus:9090/api/v1/targets 2>/dev/null | grep -c '"health":"up"' || true)
        log_info "Prometheus targets UP: $TARGETS_UP"
    else
        log_failure "Prometheus is not responding"
    fi
}

# Grafana Health Check
check_grafana() {
    log_info "Checking Grafana..."

    if timeout "$TIMEOUT" curl -sf http://grafana:3000/api/health &> /dev/null; then
        log_success "Grafana is running"
    else
        log_failure "Grafana is not responding"
    fi
}

# API Health Check
check_api() {
    log_info "Checking API instances..."

    for instance in api-1 api-2 api-3; do
        if timeout "$TIMEOUT" curl -sf "http://$instance:3000/health" &> /dev/null; then
            log_success "$instance is running"
        else
            log_failure "$instance is not responding"
        fi
    done
}

# Disk Space Check
check_disk_space() {
    log_info "Checking disk space..."

    DISK_USAGE=$(df -h / | awk 'NR==2 {print $5}' | sed 's/%//')

    if [ "$DISK_USAGE" -lt 80 ]; then
        log_success "Disk usage: ${DISK_USAGE}%"
    elif [ "$DISK_USAGE" -lt 90 ]; then
        log_warn "Disk usage is high: ${DISK_USAGE}%"
    else
        log_failure "Disk usage is critical: ${DISK_USAGE}%"
    fi
}

# Memory Check
check_memory() {
    log_info "Checking memory usage..."

    MEM_USAGE=$(free | awk 'NR==2 {printf "%.0f", $3/$2 * 100}')

    if [ "$MEM_USAGE" -lt 80 ]; then
        log_success "Memory usage: ${MEM_USAGE}%"
    elif [ "$MEM_USAGE" -lt 90 ]; then
        log_warn "Memory usage is high: ${MEM_USAGE}%"
    else
        log_failure "Memory usage is critical: ${MEM_USAGE}%"
    fi
}

# Summary
show_summary() {
    echo ""
    echo "========================================"
    echo "Health Check Summary"
    echo "========================================"
    echo "Total Checks: $TOTAL_CHECKS"
    echo -e "${GREEN}Passed: $PASSED_CHECKS${NC}"
    echo -e "${RED}Failed: $FAILED_CHECKS${NC}"
    echo "========================================"

    if [ "$FAILED_CHECKS" -eq 0 ]; then
        echo -e "${GREEN}All checks passed!${NC}"
        exit 0
    else
        echo -e "${RED}Some checks failed!${NC}"
        exit 1
    fi
}

# Main execution
main() {
    log_info "========================================"
    log_info "Health Check Script"
    log_info "Timestamp: $(date)"
    log_info "========================================"

    if [ "$CHECK_ALL" = true ]; then
        check_service check_postgres_primary
        check_service check_postgres_replicas
        check_service check_pgbouncer
        check_service check_haproxy
        check_service check_redis
        check_service check_traefik
        check_service check_prometheus
        check_service check_grafana
        check_service check_api
        check_service check_disk_space
        check_service check_memory
    else
        case "$SERVICE_NAME" in
            postgres)
                check_service check_postgres_primary
                check_service check_postgres_replicas
                ;;
            pgbouncer)
                check_service check_pgbouncer
                ;;
            haproxy)
                check_service check_haproxy
                ;;
            redis)
                check_service check_redis
                ;;
            traefik)
                check_service check_traefik
                ;;
            prometheus)
                check_service check_prometheus
                ;;
            grafana)
                check_service check_grafana
                ;;
            api)
                check_service check_api
                ;;
            *)
                log_failure "Unknown service: $SERVICE_NAME"
                exit 1
                ;;
        esac
    fi

    show_summary
}

# Run main function
main "$@"
