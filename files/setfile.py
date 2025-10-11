#!/usr/bin/env -S uv run --script

import os
import cgi
import cgitb

cgitb.enable()  # Enable debugging

form = cgi.FieldStorage()
filename = form.getvalue("filename")
action = form.getvalue("action")

if filename and action and os.path.isfile(os.path.join(os.path.dirname(__file__), 'userscripts', filename)) and action in ['enable', 'disable']:
    if action == 'enable':
        os.chmod(os.path.join(os.path.dirname(__file__), 'userscripts', filename), 0o755)
    elif action == 'disable':
        os.chmod(os.path.join(os.path.dirname(__file__), 'userscripts', filename), 0o644)  
    print("Content-Type: text/plain\n")
    print("OK")
else:
    print("Content-Type: text/plain\n")
    print("Invalid request.")