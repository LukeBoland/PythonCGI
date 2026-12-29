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
    job.enable(not job.is_enabled())
    crontools.save(cron)
    print("Job is enabled: " + str(job.is_enabled()) + "<br />\n")
else:
    print("Error: job not found")