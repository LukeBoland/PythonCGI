#!/usr/bin/env -S uv run --script

# /// script
# dependencies = [
#   "python-crontab",
# ]
# ///
import subprocess
from crontab import CronTab

print("Content-Type: text/plain\n")
print("Starting healthcheck for cron service...\n")

result = subprocess.run(['service', 'cron', 'status'], capture_output=True, text=True)
print("Process Check:", result.stdout)
print("Process Errors:", result.stderr)
print("===================================================================\n")
result = subprocess.run(['crontab', '-n', '/var/spool/cron/crontabs/root'], capture_output=True, text=True)
print("Tabfile check:", result.stderr)
print("===================================================================\n")
print("Crontab file contents:")
with open('/var/spool/cron/crontabs/root') as f:
    print(f.read())
print("===================================================================\n")
cron = CronTab(user='root')
count = 1
for job in cron:
    print("Job:", count, "command:", job.command.replace('\\r', ''), "schedule:", job.slices.render(), "comment:", job.comment.replace('\\r', ''), "enabled", job.is_enabled())
    count += 1
print("===================================================================\n")
print("Total cron jobs:", count - 1)

print("===================================================================\n")
result = subprocess.run(['uv', '--version'], capture_output=True, text=True)
print("UV Version:", result.stdout)
print("===================================================================\n")
result = subprocess.run(['python3', '--version'], capture_output=True, text=True)
print("Python Version:", result.stdout)
print("===================================================================\n")
print("\nHealthcheck complete.")