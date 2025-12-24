#!/usr/bin/env -S uv run --script

# /// script
# dependencies = [
#   "python-crontab",
# ]
# ///

import cgitb
from crontab import CronTab
import json

cgitb.enable()  # Enable debugging

cron = CronTab(user='root')
cron_entries = []
for job in cron:
    cron_entries.append({
        "command": job.command.replace('\\r', ''),
        "schedule": job.slices.render(),
        "comment": job.comment.replace('\\r', ''),
        "enabled": job.is_enabled()
    })
print("Content-Type: application/json\n")
print(json.dumps(cron_entries))