#!/usr/bin/env -S uv run --script

import os
import cgi
import cgitb
cgitb.enable()  # Enable debugging

form = cgi.FieldStorage()
filename = form.getvalue("filename")
content = form.getvalue("content")

if filename and content:
    files_dir = os.path.join(os.path.dirname(__file__), 'userscripts')
    file_path = os.path.join(files_dir, filename)
    with open(file_path, 'w') as f:
        f.write(content)
    print("Content-Type: text/plain\n")
    print("File saved successfully.")