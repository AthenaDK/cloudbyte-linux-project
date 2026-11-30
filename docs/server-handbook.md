# Server Handbook
## Server overview

The CloudByte server is a multi-user Linux machine run locally on a VM with the repository mounted at `/vagrant`, serving twelve staff across Engineering, Marketing, and Operations. Over time, it has moved from manual account and directory setup to stricter directory permissions, automated onboarding, and scheduled backups.

Centralizing team storage and routine maintenance on one box keeps access clear and repeatable without extra cloud overhead.

## Users and groups

CloudByte runs with twelve staff across three teams: Engineering, Marketing, and Operations. Each team has its own group, and two Operations staff also sit in the `admins` group for sysadmin work. Every user has a standard home directory and a shell login.

| Username | Full name | Group(s) | Department |
|---|---|---|---|
| alice | Alice Tan | engineering | Engineering |
| bob | Bob Patel | engineering | Engineering |
| carol | Carol O'Sullivan | engineering | Engineering |
| dave | Dave Yamamoto | engineering | Engineering |
| emma | Emma Kowalski | marketing | Marketing |
| frank | Frank Nguyen | marketing | Marketing |
| grace | Grace Okafor | marketing | Marketing |
| henry | Henry Mendez | operations | Operations |
| iris | Iris Brennan | operations | Operations |
| jack | Jack Hossain | operations | Operations |
| kate | Kate Reilly | operations, admins | Operations |
| leo | Leo Costa | operations, admins | Operations |

| Group | Members | Access |
|---|---|---|
| engineering | alice, bob, carol, dave | Read/write to `/shared/engineering` |
| marketing | emma, frank, grace | Read/write to `/shared/marketing` |
| operations | henry, iris, jack, kate, leo | Read/write to `/shared/operations` |
| admins | kate, leo | Write to `/shared/company-docs` and `/logs/reports`; read dropbox submissions |

Admins can post to the company notice board and reports directories and triage the dropbox; team members write only to their own folder. Rule of least-privilege as usual.

## Server layout

The `/shared` tree holds group directories, company notices, a dropbox, and backups, with group ownership and special bits keeping collaboration safe.

| Path | Owner:Group | Mode | Notes |
|---|---|---|---|
| `/shared/engineering` | `root:engineering` | `2770` | setgid for group inheritance |
| `/shared/marketing` | `root:marketing` | `2770` | setgid for group inheritance |
| `/shared/operations` | `root:operations` | `2770` | setgid for group inheritance |
| `/shared/company-docs` | `root:admins` | `2775` | Company noticeboard |
| `/shared/dropbox` | `root:admins` | `1773` | Sticky bit; write-only dropzone |
| `/shared/backups` | `root:admins` | `2770` | setgid for `admins` access to archives |

Setgid keeps new team files in the right group, while the sticky bit on `/shared/dropbox` stops users from deleting each other's drops.

## Scripts inventory

All administration and backup scripts live under `scripts/` (run via `/vagrant/scripts/` in the VM), use strict mode (`set -eo pipefail`), and check for root privileges.

| Script | Purpose | Trigger |
|---|---|---|
| `scripts/onboard-user.sh` | Creates accounts, assigns groups, and forces first-login password change | Manual (interactive or CSV) |
| `scripts/backup-shared.sh` | Archives `/shared` (excluding `/shared/backups`) to a dated `.tar.gz` and cleans partial files on interrupt/error | Scheduled cron or manual `sudo` |
| `scripts/cleanup-backups.sh` | Deletes archives older than 7 days (`-mtime +7`), with `--preview` support | Scheduled cron or manual `sudo` |
| `scripts/restore-backup.sh` | Prompts to pick an archive and target folder (defaulting under `/tmp`, blocking `/shared`), with confirmation and partial-extract cleanup | Manual `sudo` during recovery |

Keeping mutating steps behind root checks, strict mode, and cleanup traps avoids half-finished states when things go wrong.

## Scheduled jobs

Root's crontab runs recurring backup and retention jobs with full paths and appends output to dedicated logs.

| Schedule | Command | Log file |
|---|---|---|
| `0 2 * * *` | `/vagrant/scripts/backup-shared.sh >> /var/log/cloudbyte-backup.log 2>&1` | `/var/log/cloudbyte-backup.log` |
| `0 3 * * 0` | `/vagrant/scripts/cleanup-backups.sh >> /var/log/cloudbyte-cleanup.log 2>&1` | `/var/log/cloudbyte-cleanup.log` |

Redirecting both stdout and stderr (`2>&1`) into each job's log keeps cron failures and output easy to inspect later.

## Common operations

Routine tasks can be run as one-liners from the VM shell using `sudo`.

| Task | Command |
|---|---|
| Onboard users from CSV with logging | `sudo bash /vagrant/scripts/onboard-user.sh --csv /vagrant/data/new-hires.csv --log` |
| Preview CSV onboarding without changes | `sudo bash /vagrant/scripts/onboard-user.sh --csv /vagrant/data/new-hires.csv --dry-run` |
| Run a manual backup now | `sudo bash /vagrant/scripts/backup-shared.sh` |
| Preview old backup cleanup | `sudo bash /vagrant/scripts/cleanup-backups.sh --preview` |
| Restore from a backup archive | `sudo bash /vagrant/scripts/restore-backup.sh` |

Standard one-liners cut down on copy-paste mistakes during everyday admin work.

## Self-checks

Run the verification scripts from `/vagrant` to confirm each part of the setup before wrapping up or pushing changes.

| Command | What it confirms |
|---|---|
| `bash /vagrant/verify-foundations.sh` | Groups, 12 users, `/shared` tree, and setup log |
| `bash /vagrant/verify-permissions.sh` | `2770` setgid folders, `1773` sticky dropbox, sample files, and group inheritance |
| `bash /vagrant/verify-onboarding.sh` | Strict mode, root guard, `--dry-run`, CSV handling, and idempotency |
| `bash /vagrant/verify-backup.sh` | `/shared/backups` mode, `tar` exclusion, cleanup `trap`, crontab entries, and `crond` |

Running the checks after changes catches unexpected permission drift or script regressions early.