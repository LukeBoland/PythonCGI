#!/usr/bin/env -S uv run --script

# /// script
# dependencies = [
#   "python-crontab",
# ]
# ///

import cgi
import cgitb
import json

cgitb.enable()  # Enable debugging

form = cgi.FieldStorage()
jobID = form.getvalue("jobID", "")

print("Content-Type: text/plain\n")

from crontab import CronTab
cron = CronTab(user='root')

for job in cron:
    comment_json = json.loads(job.comment.replace("\\r", ""))
    if jobID == comment_json["jobID"]:
        job.enable(not job.is_enabled())
        cron.write()
        print("Job is enabled: " + str(job.is_enabled()) + "<br />\n")
        break