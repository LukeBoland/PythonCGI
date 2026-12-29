#!/usr/bin/python3

import cgi
import cgitb
import scriptfiles
cgitb.enable()  # Enable debugging

form = cgi.FieldStorage(keep_blank_values=True)
file_path = scriptfiles.path_for(form.getvalue("filename"), ".py")
content = form.getvalue("content")

if file_path and content is not None:
    with open(file_path, 'w') as f:
        f.write(content)
    print("Content-Type: text/plain\n")
    print("File saved successfully.")
else:
    print("Status: 400 Bad Request")
    print("Content-Type: text/plain\n")
    print("Invalid file name or missing content.")
