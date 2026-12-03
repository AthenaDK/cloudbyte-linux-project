#!/bin/bash
# system-health.sh: Snapshot CloudByte server health into a timestamped report.
# Author: Christian Hansen
# Created: 03.12.2026
# Purpose: Capture uptime/load, memory, disk, the top processes, service status,
#          and logged-in users; format with printf; write to /logs/health-reports/
#          and print it. (Alerts and archiving added in later steps.)
# Usage: sudo bash system-health.sh
# Usage: sudo bash system-health.sh --threshold  # allows for custome thresholds
# Usage: sudo bash system-health.sh --service   # allows for custom service checks

set -eo pipefail

# --- Help message -----------------------------------------------------------
if [[ "$1" == "-h" || "$1" == "--help" ]]; then
	grep '^# Usage:' "$0" | sed 's/^# //'
	exit 0
fi

# --- Sudo guard -----------------------------------------------------------
if [ "$EUID" -ne 0 ]; then
	echo "Error: system-health.sh must be run as root"
	echo "Hint: sudo bash $0"
	exit 1
fi

# --- Config ---------------------------------------------------------------
REPORT_DIR=/logs/health-reports
ARCHIVE_DIR="$REPORT_DIR/archive"
mkdir -p "$ARCHIVE_DIR"
REPORT="$REPORT_DIR/health-$(date +%F-%H%M%S).txt"
SERVICES="crond sshd"
DISK_THRESHOLD=80
THRESHOLD=false
SERVICE=false

# --- Argument Parsing -------------------------------------------------------
while [ $# -gt 0 ]; do
	case "$1" in
		--threshold)
			THRESHOLD=true
			DISK_THRESHOLD="$2"
			shift 2
			;;
		--service)
			SERVICE=true
			SERVICES="$SERVICES $2"
			shift 2
			;;
		*)
			echo "Error: unknown argument '$1'." >&2
			exit 1
			;;
	esac
done

# --- Generate Report ------------------------------------------------------
{	
	# Header for report
	printf '%s\n' "=== CloudByte system health: $(date -u) ==="
	printf "Host: %s\n" "$(hostname)"
	printf '\n'

	# Uptime and load status
	printf '%s\n' "--- Uptime and load ---"
	uptime
	printf '\n'

	# Memory status
	printf '%s\n' "--- Memory ---"
	free -h
	printf '\n'

	# Disk status
	printf '%s\n' "--- Disk ---"
	df -h
	printf '\n'
	
	# CPU status
	printf '%s\n' "--- Top processes by CPU ---"
	ps -eo pid,comm,%cpu,%mem --sort=-%cpu | head -n 6
	printf '\n'
	
	# Service status
	printf '%s\n' "--- Services ---"
	for svc in $SERVICES; do
		printf '%-12s %s\n' "$svc" "$(systemctl is-active "$svc")"
	done
	printf '\n'
	
	# User login status
	printf '%s\n' "--- Logged-in users ---"
	who	
	printf '\n'

	# Alert section
	printf '%s\n' "--- Alerts ---"
	disk_use=$(df --output=pcent / | tail -1 | tr -d ' %')
	zombie=$(ps -eo stat= | grep -c '^Z' || true)
	alerts=0

	if [ "$disk_use" -gt "$DISK_THRESHOLD" ]; then
		printf '%s\n' "ALERT: Disk usage is at ${disk_use}% (threshold: ${DISK_THRESHOLD}%)"
		alerts=$((alerts + 1))
	fi

	if [ "$zombie" -gt 0 ]; then
		printf '%s\n' "ALERT: Found $zombie zombie processes"
		alerts=$((alerts + 1))
	fi
	
	for svc in $SERVICES; do
		if ! systemctl is-active --quiet "$svc"; then
			printf '%s\n' "ALERT: Service $svc is not active"
                        alerts=$((alerts + 1))
		fi
	done

	if [ $alerts -eq 0 ]; then
		printf '%s\n' "No alerts. All checks within thresholds."
	fi

	printf '\n'

} | tee "$REPORT"

# --- Archive reports older than a week ------------------------------------
find "$REPORT_DIR" -maxdepth 1 -name 'health-*.txt' -mtime +7 -exec mv {} "$ARCHIVE_DIR"/ \;
