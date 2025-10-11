#!/usr/bin/env -S uv run --script

import json
import os
import stat
import cgi
import cgitb
cgitb.enable()  # Enable debugging

# Get files from the 'userscripts' directory
files_dir = os.path.join(os.path.dirname(__file__), 'userscripts')
files = [f for f in os.listdir(files_dir) if os.path.isfile(os.path.join(files_dir, f))]
filtered_files = [f for f in files if f.endswith('.py')]
filtered_files.sort()
filedata = []
for f in filtered_files:
    file_path = os.path.join(files_dir, f)
    file_stat = os.stat(file_path)
    is_executable = bool(file_stat.st_mode & stat.S_IXUSR)
    filedata.append({"name": f, "executable": is_executable})

print("Content-Type: text/json\n")
print(json.dumps(filedata))