#!/usr/bin/python3

import json
import os
import stat
import cgi
import cgitb
cgitb.enable()  # Enable debugging

# Get required file list from the specified directory

form = cgi.FieldStorage()
filetype = form.getvalue("type")

fileExt = None
if filetype == "scripts":
    files_dir = os.path.join(os.path.dirname(__file__), 'scripts')
    fileExt = ".py"
elif filetype == "logs":
    files_dir = os.path.join(os.path.dirname(__file__), '..', 'logs')
    fileExt = ".log"
if not fileExt:
    print("Status: 400 Bad Request")
    print("Content-Type: text/plain\n")
    print("Unknown type")
    raise SystemExit
files = [f for f in os.listdir(files_dir) if os.path.isfile(os.path.join(files_dir, f))]
filtered_files = [f for f in files if f.endswith(fileExt)]
filtered_files.sort()
filedata = []
for f in filtered_files:
    file_path = os.path.join(files_dir, f)
    file_stat = os.stat(file_path)
    is_executable = bool(file_stat.st_mode & stat.S_IXUSR)
    filedata.append({"name": f, "executable": is_executable})

print("Content-Type: text/json\n")
print(json.dumps(filedata))