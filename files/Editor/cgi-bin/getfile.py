#!/usr/bin/env -S uv run --script

import os
import cgi
import cgitb
cgitb.enable()  # Enable debugging

# Get file contents from the requested file
form = cgi.FieldStorage()
filename = form.getvalue("filename")
if filename[-3:] == '.py':
    files_dir = os.path.join(os.path.dirname(__file__), 'scripts')
elif filename[-4:] == '.log':
    files_dir = os.path.join(os.path.dirname(__file__), '..', 'logs')
file_path = os.path.join(files_dir, filename) if filename else None
if filename and os.path.isfile(file_path):
    with open(file_path, 'r') as f:
        content = f.read()
    print("Content-Type: text/plain\n")
    print(content)
else:
    print("Status: 404 Not Found\n")
    print("Content-Type: text/html\n")
    print("404 Not Found")