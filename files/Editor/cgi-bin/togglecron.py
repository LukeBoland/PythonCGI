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
        #print(job.command.replace("\\r", "") + "<br />\n")
        #print(job.comment.replace("\\r", "") + "<br />\n")
        #print(job.slices.render() + "<br />\n")
        #print("Job is valid " + str(job.is_valid()) + "<br />\n")
        #print("Job is enabled " + str(job.is_enabled()) + "<br />\n")
        job.enable(not job.is_enabled())
        cron.write()
        print("Job is enabled: " + str(job.is_enabled()) + "<br />\n")
        break