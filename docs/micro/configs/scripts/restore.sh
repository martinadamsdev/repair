#!/bin/bash
# ============================================================================
# WAL-G Restore Script
# ============================================================================
# Purpose: Restore PostgreSQL database from WAL-G backup
# Usage: ./restore.sh [--backup-name BACKUP_NAME] [--target-time TIMESTAMP]
# ============================================================================

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

# Configuration
BACKUP_NAME="LATEST"
TARGET_TIME=""
DATA_DIR="/var/lib/postgresql/data"
RESTORE_DIR="/var/lib/postgresql/restore"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
LOG_FILE="/var/log/wal-g/restore_${TIMESTAMP}.log"

# Parse arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --backup-name)
            BACKUP_NAME="$2"
            shift 2
            ;;
        --target-time)
            TARGET_TIME="$2"
            shift 2
            ;;
        --help)
            echo "Usage: $0 [OPTIONS]"
            echo "Options:"
            echo "  --backup-name NAME    Restore from specific backup (default: LATEST)"
            echo "  --target-time TIME    Point-in-time recovery target (format: YYYY-MM-DD HH:MM:SS)"
            echo "  --help                Show this help message"
            exit 0
            ;;
        *)
            echo "Unknown option: $1"
            echo "Use --help for usage information"
            exit 1
            ;;
    esac
done

# Functions
log_info() {
    echo -e "${GREEN}[INFO]${NC} $1" | tee -a "$LOG_FILE"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1" | tee -a "$LOG_FILE"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1" | tee -a "$LOG_FILE"
}

check_walg() {
    if ! command -v wal-g &> /dev/null; then
        log_error "WAL-G is not installed"
        exit 1
    fi
}

confirm_restore() {
    log_warn "========================================"
    log_warn "WARNING: This will OVERWRITE the current database!"
    log_warn "Backup Name: $BACKUP_NAME"
    [ -n "$TARGET_TIME" ] && log_warn "Target Time: $TARGET_TIME"
    log_warn "========================================"

    read -p "Are you sure you want to continue? (type 'yes' to confirm): " confirmation

    if [ "$confirmation" != "yes" ]; then
        log_info "Restore cancelled by user"
        exit 0
    fi
}

stop_postgres() {
    log_info "Stopping PostgreSQL..."

    if pg_isready -q; then
        pg_ctl stop -D "$DATA_DIR" -m fast
        sleep 2
    fi

    log_info "PostgreSQL stopped"
}

backup_current_data() {
    log_info "Backing up current data directory..."

    BACKUP_DIR="/var/lib/postgresql/backup_before_restore_${TIMESTAMP}"

    if [ -d "$DATA_DIR" ]; then
        mv "$DATA_DIR" "$BACKUP_DIR"
        log_info "Current data backed up to $BACKUP_DIR"
    fi
}

list_available_backups() {
    log_info "Available backups:"
    wal-g backup-list | tee -a "$LOG_FILE"
}

perform_restore() {
    log_info "Starting restore from backup: $BACKUP_NAME"

    # Create restore directory
    mkdir -p "$RESTORE_DIR"

    # Perform restore
    export WALG_LOG_LEVEL=INFO

    if [ "$BACKUP_NAME" = "LATEST" ]; then
        log_info "Restoring from latest backup..."
        wal-g backup-fetch "$RESTORE_DIR" LATEST
    else
        log_info "Restoring from backup: $BACKUP_NAME"
        wal-g backup-fetch "$RESTORE_DIR" "$BACKUP_NAME"
    fi

    local exit_code=$?

    if [ $exit_code -eq 0 ]; then
        log_info "Restore completed successfully"
    else
        log_error "Restore failed with exit code $exit_code"
        exit $exit_code
    fi
}

configure_recovery() {
    log_info "Configuring recovery settings..."

    # Create recovery configuration
    if [ -n "$TARGET_TIME" ]; then
        log_info "Configuring point-in-time recovery to: $TARGET_TIME"

        cat > "$RESTORE_DIR/recovery.signal" <<EOF
# Point-in-time recovery configuration
EOF

        cat >> "$RESTORE_DIR/postgresql.auto.conf" <<EOF
# Recovery target time
recovery_target_time = '$TARGET_TIME'
recovery_target_action = 'promote'
restore_command = 'wal-g wal-fetch %f %p'
EOF
    else
        log_info "Configuring recovery to end of WAL"

        cat > "$RESTORE_DIR/recovery.signal" <<EOF
# Recover to end of WAL
EOF

        cat >> "$RESTORE_DIR/postgresql.auto.conf" <<EOF
# Recovery configuration
recovery_target = 'latest'
recovery_target_action = 'promote'
restore_command = 'wal-g wal-fetch %f %p'
EOF
    fi

    log_info "Recovery configuration completed"
}

move_restored_data() {
    log_info "Moving restored data to data directory..."

    # Remove old data directory (already backed up)
    rm -rf "$DATA_DIR"

    # Move restored data
    mv "$RESTORE_DIR" "$DATA_DIR"

    # Set correct permissions
    chown -R postgres:postgres "$DATA_DIR"
    chmod 700 "$DATA_DIR"

    log_info "Restored data moved successfully"
}

start_postgres() {
    log_info "Starting PostgreSQL..."

    pg_ctl start -D "$DATA_DIR"

    # Wait for PostgreSQL to be ready
    local max_attempts=30
    local attempt=1

    while [ $attempt -le $max_attempts ]; do
        if pg_isready -q; then
            log_info "PostgreSQL is ready"
            return 0
        fi
        log_warn "Waiting for PostgreSQL... (attempt $attempt/$max_attempts)"
        sleep 2
        attempt=$((attempt + 1))
    done

    log_error "PostgreSQL did not start in time"
    exit 1
}

verify_restore() {
    log_info "Verifying restore..."

    # Check if PostgreSQL is running
    if pg_isready -q; then
        log_info "PostgreSQL is running"
    else
        log_error "PostgreSQL is not running"
        return 1
    fi

    # Check database connectivity
    if psql -U postgres -c '\l' &> /dev/null; then
        log_info "Database connectivity verified"
    else
        log_error "Cannot connect to database"
        return 1
    fi

    log_info "Restore verified successfully"
}

show_summary() {
    log_info "========================================"
    log_info "Restore completed successfully!"
    log_info "========================================"
    log_info "Backup Name: $BACKUP_NAME"
    [ -n "$TARGET_TIME" ] && log_info "Target Time: $TARGET_TIME"
    log_info "Data Directory: $DATA_DIR"
    log_info "Log File: $LOG_FILE"
    log_info "========================================"
}

# Main execution
main() {
    log_info "========================================"
    log_info "WAL-G Restore Script"
    log_info "Timestamp: $TIMESTAMP"
    log_info "========================================"

    # Check WAL-G
    check_walg

    # List available backups
    list_available_backups

    # Confirm restore
    confirm_restore

    # Stop PostgreSQL
    stop_postgres

    # Backup current data
    backup_current_data

    # Perform restore
    perform_restore

    # Configure recovery
    configure_recovery

    # Move restored data
    move_restored_data

    # Start PostgreSQL
    start_postgres

    # Verify restore
    if verify_restore; then
        show_summary
    else
        log_error "Restore verification failed"
        exit 1
    fi

    log_info "========================================"
    log_info "Restore script completed at $(date)"
    log_info "========================================"
}

# Run main function
main "$@"
