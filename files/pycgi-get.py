#!/usr/bin/python3
"""Request a page from this server. Used by cron's webserver jobs."""
import shutil
import sys
import time
import urllib.error
import urllib.request

url = sys.argv[1]
if not url.startswith("http://localhost:8000/"):
    sys.exit("pycgi-get only calls http://localhost:8000/")  # the token must not leave here
with open("/home/pycgi/.cron-header") as f:
    name, _, token = f.read().strip().partition(": ")

# Boot jobs can start before the server does
for delay in (1, 2, 4, 8, 16, None):
    try:
        with urllib.request.urlopen(urllib.request.Request(url, headers={name: token})) as page:
            shutil.copyfileobj(page, sys.stdout.buffer)
        break
    except urllib.error.HTTPError as error:
        sys.exit(f"{url}: {error}")
    except urllib.error.URLError as error:
        if delay is None:
            sys.exit(f"{url}: {error.reason}")
        time.sleep(delay)
