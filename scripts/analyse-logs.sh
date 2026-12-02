#!/bin/bash
# analyse-logs.sh: Analyses logs for CloudByte and generates reports.
# Author: Christian Hansen
# Created: 02.12.2026
# Purpose: Read /logs/cloudbyte-app.log, summarize severity counts,
#          the busiest hour, and CRITICAL entries, and save a timestamped
#          report under /logs/reports/ while printing to stdout.
# Usage: sudo bash analyse-logs.sh
# Usage: sudo bash analyse-logs.sh --level <INFO, WARN, ERROR, CRITICAL>

set -eo pipefail

# --- Sudo guard -----------------------------------------------------------
if [ "$EUID" -ne 0 ]; then
	echo "Error: analyse-logs.sh must be run as root."
	echo "Hint: sudo bash $0"
	exit 1
fi

# --- Config ---------------------------------------------------------------
LOG=/logs/cloudbyte-app.log
TIMESTAMP=$(date +%F_%H-%M-%S)
REPORT=/logs/reports/log-analysis-${TIMESTAMP}.txt
LEVEL=false
SELECTED_LEVEL=""

# --- Argument parsing ----------------------------------------------------
while [ $# -gt 0 ]; do
	case "$1" in
		--level)
			LEVEL=true
			SELECTED_LEVEL="$2"
			if [[ ! "$SELECTED_LEVEL" =~ ^(INFO|WARN|ERROR|CRITICAL)$ ]]; then
				echo "Error: invalid log level '$SELECTED_LEVEL'. Must be one of INFO, WARN, ERROR, CRITICAL." >&2
				exit 1
			fi
			shift 2
			;;
        -h|--help)
            grep '^# Usage:' "$0" | sed 's/^# //'
            exit 0
            ;;
		*)
			echo "Error: unknown argument '$1'." >&2
			exit 1
			;;
	esac
done

# --- Helper: filter by log level ------------------------------------------------------
filter_by_level() {
	if [ "$LEVEL" = true ]; then
		grep "\[${SELECTED_LEVEL}\]" "$LOG" || true  # Return true if no matches, so the script continues
	else
		cat "$LOG"
	fi
}

# --- Generate Report ------------------------------------------------------
{
	# If a log level was specified, print it in the report header.
if [ "$LEVEL" = true ]; then
	echo "Log Analysis Report (Level: $SELECTED_LEVEL)"
else
	echo "Log Analysis Report"
fi

# Lists total entries in the log file
total_entries=$(filter_by_level | wc -l)
echo "Source log: $LOG | Total entries: $total_entries"
echo ""

# Count by severity
echo "=== Count by Severity ==="
filter_by_level | awk '{ print $3 }' | sort | uniq -c | sort -rn
echo ""

# List busiest hour
echo "=== Busiest Hour ==="
filter_by_level | awk '{ print $2 }' | cut -c1-2 | sort | uniq -c | sort -rn | head -1
echo ""

# List CRITICAL entries
echo "=== CRITICAL ENTRIES ==="
filter_by_level | grep '\[CRITICAL\]' || echo "(none)"
echo ""
} | tee "$REPORT"
