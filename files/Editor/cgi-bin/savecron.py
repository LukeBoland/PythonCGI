#!/usr/bin/python3

import cgi
import cgitb
import json
from datetime import datetime


cgitb.enable()  # Enable debugging

form = cgi.FieldStorage()
jobID = form.getvalue("jobID", "")
schedule = form.getvalue("schedule", "")
command = form.getvalue("command", "")
comment = form.getvalue("comment", "")

print("Content-Type: text/plain\n")
from crontab import CronTab, CronSlices
import crontools
cron = CronTab(user=True)
job = crontools.find_job(cron, jobID)
if not CronSlices.is_valid(schedule):
    print("Error: invalid schedule")
elif not command.strip():
    print("Error: no command given")
elif jobID and not job:
    print("Error: job not found")
elif job:
    # Edit existing job
    job.setall(schedule)
    job.set_command(command)

    comment_json = crontools.job_info(job)
    comment_json["comment"] = comment
    comment_json["edited"] = datetime.today().strftime('%Y-%m-%d')
    job.set_comment(json.dumps(comment_json))
    crontools.save(cron)
    print("Job updated<br />\n")
else:
    # Create new job
    new_job = cron.new(command=command)
    new_job.setall(schedule)
    new_job.enable(True)

    # Create a unique jobID
    jobID = str(int(datetime.now().timestamp() * 1000))

    comment_json = {
        "jobID": jobID,
        "comment": comment,
        "created": datetime.today().strftime('%Y-%m-%d'),
        "edited": ""
    }
    new_job.set_comment(json.dumps(comment_json))
    crontools.save(cron)
    print("Job created with ID: " + jobID + "<br />\n")