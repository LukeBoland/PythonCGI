#!/usr/bin/env -S uv run --script

# /// script
# dependencies = [
#   "python-crontab",
# ]
# ///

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

print("Content-Type: text/html\n")
from crontab import CronTab
cron = CronTab(user='root')
print("Content-Type: text/plain\n")
print("Received data - jobID: {}, schedule: {}, command: {}, comment: {}".format(jobID, schedule, command, comment))
if jobID:
    # Edit existing job
    for job in cron:
        comment_json = json.loads(job.comment.replace("\\r", ""))
        if jobID == comment_json["jobID"]:
            job.setall(schedule)
            job.set_command(command)

            comment_json["comment"] = comment
            comment_json["edited"] = datetime.today().strftime('%Y-%m-%d')
            job.set_comment(json.dumps(comment_json))
            cron.write()
            print("Job updated<br />\n")
            break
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
    cron.write()
    print("Job created with ID: " + jobID + "<br />\n")