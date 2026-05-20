#!/bin/bash
# ============================================================
# server_health_monitor.sh
# Checks CPU, memory, and disk usage and saves a report
# Usage: ./server_health_monitor.sh
# ============================================================

echo "=== Server Health Monitor ==="
echo ""

# ---------- Hostname ----------
echo "Hostname:"
hostname
echo ""

# ---------- Uptime ----------
echo "System Uptime:"
uptime
echo ""

# ---------- CPU Usage ----------
echo "CPU Usage:"
CPU=$(awk '/^cpu / {idle=$5; total=0; for(i=2;i<=NF;i++) total+=$i; printf "%.1f", 100-(idle/total)*100}' /proc/stat)
echo "  CPU Usage: ${CPU}%"
echo ""

# ---------- Memory Usage ----------
echo "Memory Usage:"
free -h | awk '/^Mem:/ {
    printf "  Total: %s | Used: %s | Available: %s\n", $2, $3, $7
}'
echo ""

# ---------- Disk Usage ----------
echo "Disk Usage:"
DISK=$(df / | tail -1 | awk '{print $5}' | tr -d '%')
echo "  Root disk usage: ${DISK}%"

if [ "$DISK" -gt 80 ]; then
    echo "  WARNING: Disk usage is critical!"
else
    echo "  Disk usage is fine."
fi
echo ""

# ---------- Logging ----------
mkdir -p logs reports

echo "$(date '+%Y-%m-%d %H:%M:%S') : Script executed" >> logs/system.log

# ---------- Save Report ----------
REPORT="reports/report_$(date +%F).txt"
{
    echo "=== System Report - $(date) ==="
    echo ""
    echo "Hostname: $(hostname)"
    echo ""
    echo "Uptime:"
    uptime
    echo ""
    echo "Memory:"
    free -h
    echo ""
    echo "Disk:"
    df -h
} >> "$REPORT"

echo "Report saved to: $REPORT"
