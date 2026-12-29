#!/usr/bin/python3

import cgi
import cgitb

cgitb.enable()  # Enable debugging

form = cgi.FieldStorage()
jobID = form.getvalue("jobID", "")

print("Content-Type: text/plain\n")

from crontab import CronTab
import crontools
cron = CronTab(user=True)

job = crontools.find_job(cron, jobID)
if job:
    cron.remove(job)
    crontools.save(cron)
    print("Job deleted")
else:
    print("Error: job not found")