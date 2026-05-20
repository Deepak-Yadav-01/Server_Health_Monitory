#!/bin/bash
# ============================================================
# server_health_monitor.sh
# Monitors CPU, memory, disk usage; logs results; sends alerts
# Usage: ./server_health_monitor.sh [--threshold <0-100>] [--help]
# ============================================================

set -euo pipefail

# ---------- Defaults ----------
THRESHOLD=80
LOGFILE="logs/system.log"
ALERT_EMAIL=""           # set with --email flag
SLACK_WEBHOOK=""         # set with --slack flag

# ---------- Colors ----------
RED='\033[0;31m'
YELLOW='\033[1;33m'
GREEN='\033[0;32m'
NC='\033[0m' # No Color

# ---------- Usage ----------
usage() {
    echo "Usage: $0 [OPTIONS]"
    echo ""
    echo "Options:"
    echo "  --threshold <N>   Disk % to trigger warning (default: 80)"
    echo "  --email <addr>    Email address for critical alerts"
    echo "  --slack <url>     Slack webhook URL for critical alerts"
    echo "  --help            Show this help message"
    exit 0
}

# ---------- Argument Parsing ----------
while [[ $# -gt 0 ]]; do
    case "$1" in
        --threshold)
            THRESHOLD="$2"
            shift 2
            ;;
        --email)
            ALERT_EMAIL="$2"
            shift 2
            ;;
        --slack)
            SLACK_WEBHOOK="$2"
            shift 2
            ;;
        --help)
            usage
            ;;
        *)
            echo "Unknown option: $1"
            usage
            ;;
    esac
done

# ---------- Setup directories ----------
mkdir -p logs reports

REPORT="reports/report_$(date +%F).txt"
TIMESTAMP=$(date '+%Y-%m-%d %H:%M:%S')

# ---------- Logging helper ----------
log() {
    echo "[$TIMESTAMP] $1" | tee -a "$LOGFILE"
}

# ---------- Alert helpers ----------
send_email_alert() {
    local subject="$1"
    local body="$2"
    if [[ -n "$ALERT_EMAIL" ]] && command -v mail &>/dev/null; then
        echo "$body" | mail -s "$subject" "$ALERT_EMAIL"
        log "Email alert sent to $ALERT_EMAIL"
    fi
}

send_slack_alert() {
    local message="$1"
    if [[ -n "$SLACK_WEBHOOK" ]] && command -v curl &>/dev/null; then
        curl -s -X POST -H 'Content-type: application/json' \
            --data "{\"text\":\"$message\"}" \
            "$SLACK_WEBHOOK" > /dev/null
        log "Slack alert sent"
    fi
}

# ---------- Check Functions ----------
check_cpu() {
    # Cross-distro compatible: reads from /proc/stat for accuracy
    local cpu_idle
    cpu_idle=$(awk '/^cpu / {idle=$5; total=0; for(i=2;i<=NF;i++) total+=$i; printf "%.1f", (idle/total)*100}' /proc/stat)
    local cpu_usage
    cpu_usage=$(awk "BEGIN {printf \"%.1f\", 100 - $cpu_idle}")
    echo "$cpu_usage"
}

check_memory() {
    free -h | awk '/^Mem:/ {
        printf "  Total: %s | Used: %s | Free: %s | Available: %s\n", $2, $3, $4, $7
    }'
}

check_disk() {
    local usage
    usage=$(df / | tail -1 | awk '{print $5}' | tr -d '%')
    echo "$usage"
}

# ---------- Main Report ----------
print_section() {
    echo ""
    echo "--- $1 ---"
}

{
    echo "========================================"
    echo "      Server Health Monitor Report"
    echo "========================================"
    echo "Generated : $TIMESTAMP"
    echo "Hostname  : $(hostname)"

    print_section "System Uptime"
    uptime

    print_section "CPU Usage"
    CPU=$(check_cpu)
    echo "  CPU Usage: ${CPU}%"
    if (( $(echo "$CPU > 90" | bc -l) )); then
        echo -e "  ${RED}WARNING: CPU usage critical (${CPU}%)${NC}"
        send_email_alert "CPU Critical on $(hostname)" "CPU at ${CPU}%"
        send_slack_alert ":rotating_light: CPU critical on $(hostname): ${CPU}%"
    elif (( $(echo "$CPU > 70" | bc -l) )); then
        echo -e "  ${YELLOW}Note: CPU usage elevated (${CPU}%)${NC}"
    else
        echo -e "  ${GREEN}CPU OK${NC}"
    fi

    print_section "Memory Usage"
    check_memory

    print_section "Disk Usage"
    DISK=$(check_disk)
    echo "  Root disk usage: ${DISK}%"
    if [ "$DISK" -gt "$THRESHOLD" ]; then
        echo -e "  ${RED}WARNING: Disk usage critical (${DISK}% > threshold ${THRESHOLD}%)${NC}"
        send_email_alert "Disk Critical on $(hostname)" "Disk at ${DISK}% (threshold: ${THRESHOLD}%)"
        send_slack_alert ":rotating_light: Disk critical on $(hostname): ${DISK}% used (threshold: ${THRESHOLD}%)"
    elif [ "$DISK" -gt $(( THRESHOLD - 10 )) ]; then
        echo -e "  ${YELLOW}Note: Disk usage approaching threshold (${DISK}%)${NC}"
    else
        echo -e "  ${GREEN}Disk OK (${DISK}%)${NC}"
    fi

    print_section "Full Disk Overview"
    df -h

    echo ""
    echo "========================================"
    echo "              End of Report"
    echo "========================================"

} | tee "$REPORT"

log "Script executed successfully. Report saved to $REPORT"

