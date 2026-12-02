#!/bin/bash
# analyse-logs.sh: Analyses logs for CloudByte and generates reports.
# Author: Christian Hansen
# Created: 02.12.2026
# Purpose: Read /logs/cloudbyte-app.log, summarize severity counts,
#          the busiest hour, and CRITICAL entries, and save a timestamped
#          report under /logs/reports/ while printing to stdout.
# Usage: sudo bash scripts/analyse-logs.sh

set -eo pipefail

# --- Sudo guard -----------------------------------------------------------
if [ "$EUID" -ne 0 ]; then
	echo "Error: analyser-logs.sh must be run as root."
	echo "Hint: sudo bash $0"
	exit 1
fi

# --- Config ---------------------------------------------------------------
LOG=/logs/cloudbyte-app.log
TIMESTAMP=$(date +%F_%H-%M-%S)
REPORT=/logs/reports/log-analysis-${TIMESTAMP}.txt

# --- Generate Report ------------------------------------------------------

{
total_entries=$(wc -l < "$LOG")
echo "Log Analysis Report"
echo "Source log: $LOG | Total entries: $total_entries"
echo ""

# Count by severity
echo "=== Count by Severity ==="
awk '{ print $3 }' "$LOG" | sort | uniq -c | sort -rn
echo ""

# List busiest hour
echo "=== Busiest Hour ==="
awk '{ print $2 }' "$LOG" | cut -c1-2 | sort | uniq -c | sort -rn | head -1
echo ""

# List CRITICAL entries
echo "=== CRITIAL ENTRIES ==="
grep '\[CRITICAL\]' "$LOG" || echo "(none)"
echo ""

} | tee "$REPORT"
