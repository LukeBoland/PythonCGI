#!/usr/bin/python3

import os
import cgi
import cgitb
import scriptfiles

cgitb.enable()  # Enable debugging

form = cgi.FieldStorage()
file_path = scriptfiles.path_for(form.getvalue("filename"), ".py")
modes = {"enable": 0o755, "disable": 0o644}
mode = modes.get(form.getvalue("action"))
if file_path and mode and os.path.isfile(file_path):
    os.chmod(file_path, mode)
    print("Content-Type: text/plain\n")
    print("OK")
else:
    print("Status: 400 Bad Request")
    print("Content-Type: text/plain\n")
    print("Invalid request.")
