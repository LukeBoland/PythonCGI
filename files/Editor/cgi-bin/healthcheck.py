#!/usr/bin/python3
import json
import subprocess


def output(*command):
    result = subprocess.run(command, capture_output=True, text=True)
    return result.returncode == 0, (result.stdout + result.stderr).strip()


# Not "service cron status": that needs root
running = output("pidof", "cron")[0]
valid, problems = output("crontab", "-n", "/data/cron.tab")
listed, crontab = output("crontab", "-l")
uv, uv_version = output("uv", "--version")
python, python_version = output("python3", "--version")

print("Content-Type: application/json\n")
print(json.dumps({
    "checks": [
        {"name": "Cron", "ok": running, "detail": "cron is running" if running else "cron is NOT running"},
        {"name": "Saved cron jobs", "ok": valid, "detail": "/data/cron.tab is valid" if valid else problems},
        {"name": "UV", "ok": uv, "detail": uv_version},
        {"name": "Python", "ok": python, "detail": python_version},
    ],
    "crontab": crontab,
}))
