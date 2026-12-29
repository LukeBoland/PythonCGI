#!/usr/bin/python3

import os
import cgi
import cgitb
import scriptfiles
cgitb.enable()  # Enable debugging

# Get file contents from the requested file
form = cgi.FieldStorage()
file_path = scriptfiles.path_for(form.getvalue("filename"), ".py", ".log")
if file_path and os.path.isfile(file_path):
    with open(file_path, 'r') as f:
        content = f.read()
    print("Content-Type: text/plain\n")
    print(content, end="")
else:
    print("Status: 404 Not Found")
    print("Content-Type: text/plain\n")
    print("404 Not Found")
