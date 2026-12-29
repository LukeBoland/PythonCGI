"""Shared by the cron CGI scripts."""
import json
import os
import subprocess

# The live crontab is inside the container; this copy is on the volume and
# runserver.sh loads it at start.
SAVED = "/var/www/html/cgi-bin/scripts/cron.tab"


def job_info(job):
    """The job's JSON comment, or {} for a line written by hand."""
    try:
        info = json.loads(job.comment.replace("\\r", ""))
    except ValueError:
        return {}
    return info if isinstance(info, dict) else {}


def find_job(cron, jobID):
    for job in cron:
        if jobID and job_info(job).get("jobID") == jobID:
            return job
    return None


def save(cron):
    cron.write()
    text = subprocess.run(["crontab", "-l"], check=True, capture_output=True, text=True).stdout
    with open(SAVED + ".tmp", "w") as f:
        f.write(text)
    os.replace(SAVED + ".tmp", SAVED)
