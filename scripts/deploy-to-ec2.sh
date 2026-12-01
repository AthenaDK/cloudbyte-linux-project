#!/bin/bash
# deploy-to-ec2.sh: CloudByte Solutions EC2 deployment helper
# Author: Christian Hansen
# Created: 01.12.2026
# Purpose: Sync scripts/, data/, and verify-ec2.sh from the host to
#          ~/cloud-course/linux-project/ on EC2 in one command.
# Usage: bash scripts/deploy-to-ec2.sh
# Usage: bash scripts/deploy-to-ec2.sh --dry-run
# Usage: bash scripts/deploy-to-ec2.sh --help

set -eo pipefail

# --- Config ---------------------------------------------------------------
REMOTE_HOST="cloudbyte-ec2"
REMOTE_DIR="~/cloud-course/linux-project"
DRY_RUN=false

# --- Argument parsing ----------------------------------------------------
while [ $# -gt 0 ]; do
    case "$1" in
        --dry-run)
            DRY_RUN=true
            shift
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

# --- Deploy ---------------------------------------------------------------
if [ "$DRY_RUN" = true ]; then
    echo "Dry run: would ensure directory '$REMOTE_HOST:$REMOTE_DIR' exists."
    echo "Dry run: would copy 'scripts/' to '$REMOTE_HOST:$REMOTE_DIR/'."
    echo "Dry run: would copy 'data/' to '$REMOTE_HOST:$REMOTE_DIR/'."
    echo "Dry run: would copy 'verify-ec2.sh' to '$REMOTE_HOST:$REMOTE_DIR/'."
    exit 0
fi

ssh "$REMOTE_HOST" "mkdir -p $REMOTE_DIR"
scp -r scripts "$REMOTE_HOST:$REMOTE_DIR/"
scp -r data "$REMOTE_HOST:$REMOTE_DIR/"
scp verify-ec2.sh "$REMOTE_HOST:$REMOTE_DIR/"

echo "Deployed scripts/, data/, and verify-ec2.sh to $REMOTE_HOST:$REMOTE_DIR."