# CloudByte Solutions, Linux Server Project

A multi-user Linux server for CloudByte Solutions, a fictional 12-person startup,
built first on a local VM and deployed to an AWS EC2 Amazon Linux 2023 instance.
It covers user and group administration, permission-controlled shared storage,
automated backups and restores, log generation and analysis, cron scheduling, and
system-health reporting with threshold and service alerts.

## Skills demonstrated

- User and group administration; permission models and least-privilege design
- Bash automation: onboarding, backups and restores, log analysis, health reporting
- Scheduling with cron; reading and parsing log files
- Deploying and operating a remote server over SSH on AWS EC2

## Repository layout

```text
linux-project/
├── README.md
├── Vagrantfile
├── data/
│   ├── cloudbyte-users.csv          # company staff and role roster
│   └── new-hires.csv                # sample onboarding input for repeat/idempotent runs
├── docs/
│   ├── aliases/
│   │   └── zz-cloudbyte-aliases.sh  # shell aliases for CloudByte workflows
│   ├── differences-log.txt          # local-VM-to-EC2 adaptation notes
│   ├── permissions-test-report.md   # recorded permission test results
│   ├── server-handbook.md           # server reference notes
│   └── server-setup-log.txt         # initial server setup log
├── scripts/
│   ├── analyse-logs.sh              # severity counts, busiest hour, CRITICALs, and --level filter
│   ├── backup-shared.sh             # date-stamped /shared archives with partial-file trap
│   ├── cleanup-backups.sh           # 7-day archive retention with --preview
│   ├── deploy-to-ec2.sh             # syncs scripts, data, and verifier to EC2
│   ├── log-generator.sh             # generates weighted synthetic app logs at /logs/cloudbyte-app.log
│   ├── onboard-user.sh              # interactive, CSV, --dry-run, and --log user creation
│   ├── restore-backup.sh            # interactive archive selector and safe restore target guard
│   └── system-health.sh             # health snapshot, alerts, --threshold/--service/--help, archiving
├── verify-backup.sh                 # checks backup directory, scripts, and cron jobs
├── verify-ec2.sh                    # checks EC2 deployment state
├── verify-foundations.sh            # checks groups, users, directories, and setup log
├── verify-health.sh                 # checks health dashboard script and cron schedule
├── verify-logs.sh                   # checks log generator and analyzer setup
├── verify-onboarding.sh             # end-to-end checks for user onboarding script and CSVs
└── verify-permissions.sh            # checks team folders, dropbox modes, and setgid propagation

## Section 1: Server Foundations
Built the core of the server: four groups (engineering, marketing, operations, admins), twelve user accounts, 
and a directory tree under /shared with group-based access control.

### Groups and users

| Group | Members |
|---|---|
| engineering | alice, bob, carol, dave |
| marketing | emma, frank, grace |
| operations | henry, iris, jack, kate, leo |
| admins | kate, leo |

### Directory structure

| Path | Group | Mode |
|---|---|---|
| /shared/engineering | engineering | `770` |
| /shared/marketing | marketing | `770` |
| /shared/operations | operations | `770` |
| /shared/company-docs | admins | `775` |
| /logs/reports | admins | `775` |

### Verification

`verify-foundations.sh` checks the groups, users, directories and setup
log in one go. Run it on the VM with:

(Vagrant): repo is mounted at /vagrant: bash /vagrant/verify-foundations.sh


## Section 2: File Management and Permissions
Hardened the team folders and added a shared dropbox. Setgid makes team
ownership reliable; the sticky bit makes the dropbox tamper-resistant.
A permissions test report found in (docs/permissions-test-report.md) records what was attempted and what happened.

### Updated directory modes

| Path | Owner:Group | Mode | What's special |
|---|---|---|---|
| `/shared/engineering` | `root:engineering` | `2770` | setgid set |
| `/shared/marketing` | `root:marketing` | `2770` | setgid set |
| `/shared/operations` | `root:operations` | `2770` | setgid set |
| `/shared/dropbox` | `root:admins` | `1773` | sticky bit; others can write but not list |

### Verification

`verify-permissions.sh` checks the team folders, the dropbox, the sample
files, and setgid propagation. Run it on the VM with:
    # (Vagrant): repo is mounted at /vagrant
    bash /vagrant/verify-permissions.sh


## Section 3: User Onboarding Automation

Replaced Section 1's manual user-creation work with a single script,
`scripts/onboard-user.sh`, that takes either an interactive prompt or a
CSV of new hires. Strict mode catches failures early, a `create_user`
function carries the four mutating commands, and `--dry-run` lets the
script be exercised without touching real accounts.

Additionally, users created using this script are prompted to change their password upon first login.

### Script flags

| Flag             | Purpose                                                   |
|------------------|-----------------------------------------------------------|
| `--csv PATH`     | Read users from a CSV (`username,group,fullname`)         |
| `--dry-run`      | Print intended actions without creating anything          |
| `-h`, `--help`   | Print the Usage block from the script header              |

A sample CSV ships at `data/new-hires.csv` for repeat runs and
idempotency checks.

## Optional audit logging 
(--log): Off by default. When passed (including with --csv), 
each newly created user appends a timestamped entry to /var/log/cloudbyte-onboarding.log. 
Skipped users, failed group lookups, and --dry-run runs do not write to the log.

### Verification

`verify-onboarding.sh` walks the script and the CSV end-to-end and
prints a ✅ or ❌ for each requirement. Run it on the VM with:

(Vagrant): repo is mounted at /vagrant: bash /vagrant/verify-onboarding.sh

## Section 4: Backup Automation

Built two scheduled scripts to keep the team folders backed up.
`scripts/backup-shared.sh` archives the whole `/shared` tree (excluding the
backup directory itself) into a date-stamped `.tar.gz` under
`/shared/backups`, with a `trap` that removes a partial archive if the
script is interrupted mid-run. `scripts/cleanup-backups.sh` prunes archives
older than seven days, with a `--preview` flag that lists what would go
without deleting anything. Root cron drives both.

Script added: scripts/restore-backup.sh provides an interactive restore workflow (run with sudo). 
It checks /shared/backups for existing archives, presents a numbered menu to choose one, 
and prompts for a target directory—defaulting to /tmp/restore-$(date +%F-%H%M%S)
if left blank while blocking /shared and paths under it to protect live data. 
It asks for confirmation before extracting and uses a trap to clean up partial extractions if interrupted or failed.

### Schedule

| Script                       | Schedule    | Log file                         |
|------------------------------|-------------|----------------------------------|
| `scripts/backup-shared.sh`   | `0 2 * * *` | `/var/log/cloudbyte-backup.log`  |
| `scripts/cleanup-backups.sh` | `0 3 * * 0` | `/var/log/cloudbyte-cleanup.log` |

### Verification

`verify-backup.sh` walks the backup directory, both scripts, and the
crontab in one go and prints a ✅ or ❌ for each requirement. Run it on
the VM with:

(Vagrant): repo is mounted at /vagrant: bash /vagrant/verify-backup.sh

## Section 6: EC2 Deployment

Deployed the CloudByte server to a t3.micro Amazon Linux 2023 EC2 instance.
Rebuilt the four groups, the twelve users (kate and leo dual-grouped into
`admins`), and the full `/shared/` tree from scratch on the new host. Sent the
two existing docs and the three scripts across with `scp`, re-established the
backup and cleanup cron pipeline with EC2-absolute paths, and wrote a reflective
`differences-log.txt` recording what changed between the local VM and the cloud.

Files added this section:
- `verify-ec2.sh`: runs on EC2, checks the whole deployment from scratch.
- `data/cloudbyte-users.csv`: the company staff and role roster.
- `docs/differences-log.txt`: local-VM-versus-EC2 reflection.
- `scripts/deploy-to-ec2.sh`: optional host-side helper that re-syncs scripts,
  data, and the verifier to EC2 in one command.

## Section 7: Log Analysis Tools

Built two log-analysis scripts on the EC2 server. `log-generator.sh` fabricates a
synthetic application log at `/logs/cloudbyte-app.log` with weighted severity
levels spread across the day. `analyse-logs.sh` summarises it into a timestamped
report under `/logs/reports/`: counts by severity, the busiest hour, and every
CRITICAL entry, using a `sort | uniq -c | sort -rn` pipeline. Scheduled the
analysis hourly via cron, and added `verify-logs.sh` to check the scripts.

Added `--level <INFO|WARN|ERROR|CRITICAL>` (and `--help`) argument parsing to
`analyse-logs.sh`. By default it reports across all entries, and when `--level`
is passed it scopes the entire report to that severity level.

## Section 8: System Health Dashboard

Built system-health.sh on the EC2 server. It snapshots uptime/load, memory,
disk, the top processes by CPU, the status of crond and sshd (plus extra
services via --service), and logged-in users into a printf-formatted,
timestamped report under /logs/health-reports/. It raises basic alerts (disk
over 80% by default or a custom --threshold value, zombie processes, a
monitored service down), supports --help / -h before the root guard, and
archives reports older than a week. Scheduled every 2 hours via cron, and added
verify-health.sh to check the script and cron.

### CLI Options

* `--threshold x` — Override the default `80%` root disk usage alert threshold for that run.
* `--service NAME` — Append an extra service name to check and monitor alongside `crond` and `sshd`.
* `--help` / `-h` — Print usage information and exit before the root check without generating a report.