#!/usr/bin/python3
import subprocess
from crontab import CronTab

print("Content-Type: text/plain\n")
print("Starting healthcheck for cron service...\n")

# Not "service cron status": that needs root
result = subprocess.run(['pidof', 'cron'], capture_output=True, text=True)
print("Process Check:", "cron is running" if result.returncode == 0 else "cron is NOT running")
print("Process Errors:", result.stderr)
print("===================================================================\n")
result = subprocess.run(['crontab', '-n', '/var/www/html/cgi-bin/scripts/cron.tab'], capture_output=True, text=True)
print("Tabfile check:", result.stderr)
print("===================================================================\n")
print("Crontab file contents:")
print(subprocess.run(['crontab', '-l'], capture_output=True, text=True).stdout)
print("===================================================================\n")
cron = CronTab(user=True)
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