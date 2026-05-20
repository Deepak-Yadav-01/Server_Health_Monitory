#!/bin/bash

echo "===Server Health Monitor==="

echo ""
echo "HostName:" 
hostname

echo ""
echo "System Uptime:"
uptime

echo""
echo "CPU Usage"
CPU=$(top -bn1 | grep "Cpu" | awk '{print $2}')
echo "CPU Usages: $CPU%"

echo""
echo "Memory Usage"
check_memory(){
free -h
}
check_memory

echo""
echo "Disk Usage"
USAGE=$(df / | tail -1 | awk '{print $5}' | sed 's/%//')

if [ "$USAGE" -gt 80 ]; then
	echo "Warning: Disk usage critical!"
else
	echo "Disk Usage Fine "
fi

LOGFILE="logs/system.log"
echo "$(date) : Script executed" >> $LOGFILE

REPORT="reports/reports_$(date +%F).txt"
{
	echo "System Report"
	uptime 
	free -h
	df -h
}>>$REPORT

