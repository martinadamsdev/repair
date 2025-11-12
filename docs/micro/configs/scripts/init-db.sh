#!/bin/bash
# ============================================================================
# Database Initialization Script
# ============================================================================
# Purpose: Initialize PostgreSQL databases, users, and extensions
# Usage: ./init-db.sh
# ============================================================================

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Configuration
DB_HOST="${POSTGRES_HOST:-postgres-primary}"
DB_PORT="${POSTGRES_PORT:-5432}"
DB_ADMIN_USER="${POSTGRES_USER:-postgres}"
DB_ADMIN_PASSWORD="${POSTGRES_PASSWORD}"
DB_NAME="${DATABASE_NAME:-repair_db}"
APP_USER="${APP_USER:-app_user}"
APP_PASSWORD="${APP_PASSWORD}"
READ_USER="${READ_USER:-read_user}"
READ_PASSWORD="${READ_PASSWORD}"

# Functions
log_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

check_postgres() {
    log_info "Checking PostgreSQL connection..."
    if PGPASSWORD="$DB_ADMIN_PASSWORD" psql -h "$DB_HOST" -p "$DB_PORT" -U "$DB_ADMIN_USER" -c '\q' 2>/dev/null; then
        log_info "PostgreSQL is ready"
        return 0
    else
        log_error "Cannot connect to PostgreSQL"
        return 1
    fi
}

wait_for_postgres() {
    log_info "Waiting for PostgreSQL to be ready..."
    local max_attempts=30
    local attempt=1

    while [ $attempt -le $max_attempts ]; do
        if check_postgres; then
            return 0
        fi
        log_warn "Attempt $attempt/$max_attempts failed. Retrying in 2 seconds..."
        sleep 2
        attempt=$((attempt + 1))
    done

    log_error "PostgreSQL did not become ready in time"
    exit 1
}

create_database() {
    log_info "Creating database '$DB_NAME'..."

    PGPASSWORD="$DB_ADMIN_PASSWORD" psql -h "$DB_HOST" -p "$DB_PORT" -U "$DB_ADMIN_USER" <<EOF
-- Create database if not exists
SELECT 'CREATE DATABASE $DB_NAME'
WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = '$DB_NAME')\gexec

-- Connect to database
\c $DB_NAME

-- Enable extensions
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pgcrypto";
CREATE EXTENSION IF NOT EXISTS "pg_stat_statements";
CREATE EXTENSION IF NOT EXISTS "pg_trgm";

EOF

    log_info "Database '$DB_NAME' created successfully"
}

create_users() {
    log_info "Creating database users..."

    PGPASSWORD="$DB_ADMIN_PASSWORD" psql -h "$DB_HOST" -p "$DB_PORT" -U "$DB_ADMIN_USER" -d "$DB_NAME" <<EOF
-- Create application user
DO \$\$
BEGIN
    IF NOT EXISTS (SELECT FROM pg_user WHERE usename = '$APP_USER') THEN
        CREATE USER $APP_USER WITH PASSWORD '$APP_PASSWORD';
    END IF;
END
\$\$;

-- Grant privileges to application user
GRANT CONNECT ON DATABASE $DB_NAME TO $APP_USER;
GRANT USAGE ON SCHEMA public TO $APP_USER;
GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA public TO $APP_USER;
GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA public TO $APP_USER;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON TABLES TO $APP_USER;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON SEQUENCES TO $APP_USER;

-- Create read-only user
DO \$\$
BEGIN
    IF NOT EXISTS (SELECT FROM pg_user WHERE usename = '$READ_USER') THEN
        CREATE USER $READ_USER WITH PASSWORD '$READ_PASSWORD';
    END IF;
END
\$\$;

-- Grant read-only privileges
GRANT CONNECT ON DATABASE $DB_NAME TO $READ_USER;
GRANT USAGE ON SCHEMA public TO $READ_USER;
GRANT SELECT ON ALL TABLES IN SCHEMA public TO $READ_USER;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT SELECT ON TABLES TO $READ_USER;

-- Create Grafana user (for metrics database)
DO \$\$
BEGIN
    IF NOT EXISTS (SELECT FROM pg_user WHERE usename = 'grafana') THEN
        CREATE USER grafana WITH PASSWORD '${GRAFANA_DB_PASSWORD}';
        CREATE DATABASE grafana OWNER grafana;
    END IF;
END
\$\$;

EOF

    log_info "Users created successfully"
}

configure_pg_hba() {
    log_info "Configuring pg_hba.conf..."

    # This should be done via PostgreSQL configuration files
    # or Docker entrypoint scripts, not here
    log_warn "pg_hba.conf should be configured in PostgreSQL Dockerfile"
}

create_schemas() {
    log_info "Creating database schemas..."

    PGPASSWORD="$DB_ADMIN_PASSWORD" psql -h "$DB_HOST" -p "$DB_PORT" -U "$DB_ADMIN_USER" -d "$DB_NAME" <<EOF
-- Create schemas (if needed)
-- CREATE SCHEMA IF NOT EXISTS auth;
-- CREATE SCHEMA IF NOT EXISTS api;

-- Grant schema permissions
-- GRANT USAGE ON SCHEMA auth TO $APP_USER;
-- GRANT USAGE ON SCHEMA api TO $APP_USER;

EOF

    log_info "Schemas created successfully"
}

configure_replication() {
    log_info "Configuring replication settings..."

    PGPASSWORD="$DB_ADMIN_PASSWORD" psql -h "$DB_HOST" -p "$DB_PORT" -U "$DB_ADMIN_USER" <<EOF
-- Create replication user
DO \$\$
BEGIN
    IF NOT EXISTS (SELECT FROM pg_user WHERE usename = 'replicator') THEN
        CREATE USER replicator WITH REPLICATION LOGIN PASSWORD '${REPLICATION_PASSWORD}';
    END IF;
END
\$\$;

-- Grant replication privileges
GRANT USAGE ON SCHEMA pg_catalog TO replicator;

EOF

    log_info "Replication configured successfully"
}

show_summary() {
    log_info "============================================"
    log_info "Database Initialization Complete!"
    log_info "============================================"
    log_info "Database: $DB_NAME"
    log_info "Host: $DB_HOST:$DB_PORT"
    log_info "Application User: $APP_USER"
    log_info "Read-Only User: $READ_USER"
    log_info "============================================"
}

# Main execution
main() {
    log_info "Starting database initialization..."

    # Wait for PostgreSQL
    wait_for_postgres

    # Create database
    create_database

    # Create users
    create_users

    # Create schemas
    create_schemas

    # Configure replication
    configure_replication

    # Show summary
    show_summary

    log_info "Database initialization completed successfully!"
}

# Run main function
main "$@"
