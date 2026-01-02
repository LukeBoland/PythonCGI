#!/usr/bin/env -S uv run --script

# /// script
# dependencies = [
#   "python-crontab",
# ]
# ///

import cgi
import cgitb

cgitb.enable()  # Enable debugging

form = cgi.FieldStorage()
comment = form.getvalue("comment")
schedule = form.getvalue("schedule")
command = form.getvalue("command")

print("Content-Type: text/html\n")

from crontab import CronTab
cron = CronTab(user='root')

for job in cron:
    if job.comment.replace("\\r", "") == comment and job.command.replace("\\r", "") == command and job.slices.render() == schedule:
        cron.remove(job)
        cron.write()
        print("Job deleted")
        break