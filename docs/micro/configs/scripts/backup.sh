#!/bin/bash
# ============================================================================
# WAL-G Backup Script
# ============================================================================
# Purpose: Perform PostgreSQL backups using WAL-G
# Usage: ./backup.sh [--delta] [--full]
# ============================================================================

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

# Configuration
BACKUP_TYPE="FULL"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
LOG_FILE="/var/log/wal-g/backup_${TIMESTAMP}.log"

# Parse arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --delta)
            BACKUP_TYPE="DELTA"
            shift
            ;;
        --full)
            BACKUP_TYPE="FULL"
            shift
            ;;
        *)
            echo "Unknown option: $1"
            echo "Usage: $0 [--delta] [--full]"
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

check_postgres() {
    if ! pg_isready -q; then
        log_error "PostgreSQL is not ready"
        exit 1
    fi
}

pre_backup_checks() {
    log_info "Performing pre-backup checks..."

    check_walg
    check_postgres

    # Check disk space
    DISK_USAGE=$(df -h /var/lib/postgresql/data | awk 'NR==2 {print $5}' | sed 's/%//')
    if [ "$DISK_USAGE" -gt 90 ]; then
        log_warn "Disk usage is high: ${DISK_USAGE}%"
    fi

    log_info "Pre-backup checks passed"
}

perform_backup() {
    log_info "Starting $BACKUP_TYPE backup at $(date)"

    # Set WAL-G environment
    export WALG_LOG_LEVEL=INFO

    if [ "$BACKUP_TYPE" = "DELTA" ]; then
        log_info "Performing delta backup..."
        wal-g backup-push /var/lib/postgresql/data --delta-from-name LATEST
    else
        log_info "Performing full backup..."
        wal-g backup-push /var/lib/postgresql/data
    fi

    local exit_code=$?

    if [ $exit_code -eq 0 ]; then
        log_info "Backup completed successfully"
    else
        log_error "Backup failed with exit code $exit_code"
        exit $exit_code
    fi
}

list_backups() {
    log_info "Current backups:"
    wal-g backup-list | tee -a "$LOG_FILE"
}

cleanup_old_backups() {
    log_info "Cleaning up old backups..."

    # Keep last 30 days of backups
    RETENTION_DAYS=${BACKUP_RETENTION_DAYS:-30}

    log_info "Retaining backups from last $RETENTION_DAYS days"
    wal-g delete retain FULL "$RETENTION_DAYS" --confirm

    log_info "Cleanup completed"
}

send_notification() {
    local status=$1
    local message=$2

    # Send notification (customize based on your notification system)
    if command -v curl &> /dev/null && [ -n "$SLACK_WEBHOOK_URL" ]; then
        curl -X POST "$SLACK_WEBHOOK_URL" \
            -H 'Content-Type: application/json' \
            -d "{\"text\":\"PostgreSQL Backup $status: $message\"}"
    fi
}

calculate_backup_size() {
    log_info "Calculating backup size..."

    BACKUP_SIZE=$(wal-g backup-list --detail | tail -1 | awk '{print $3}')
    log_info "Latest backup size: $BACKUP_SIZE"
}

verify_backup() {
    log_info "Verifying backup integrity..."

    # List backups to verify upload
    if wal-g backup-list | grep -q "$(date +%Y-%m-%d)"; then
        log_info "Backup verified successfully"
        return 0
    else
        log_error "Backup verification failed"
        return 1
    fi
}

# Main execution
main() {
    log_info "========================================"
    log_info "WAL-G Backup Script"
    log_info "Backup Type: $BACKUP_TYPE"
    log_info "Timestamp: $TIMESTAMP"
    log_info "========================================"

    # Pre-backup checks
    pre_backup_checks

    # Perform backup
    perform_backup

    # Calculate backup size
    calculate_backup_size

    # Verify backup
    if verify_backup; then
        send_notification "Success" "Backup completed successfully"
    else
        send_notification "Failed" "Backup verification failed"
        exit 1
    fi

    # List backups
    list_backups

    # Cleanup old backups (if full backup)
    if [ "$BACKUP_TYPE" = "FULL" ]; then
        cleanup_old_backups
    fi

    log_info "========================================"
    log_info "Backup script completed at $(date)"
    log_info "Log file: $LOG_FILE"
    log_info "========================================"
}

# Run main function
main "$@"
