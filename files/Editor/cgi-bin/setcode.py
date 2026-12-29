#!/usr/bin/python3

import cgi
import json
import os

import securitycode

form = cgi.FieldStorage()
filename = form.getvalue("filename", "")
print("Content-Type: application/json\n")

if not filename.endswith(".py") or filename not in os.listdir(securitycode.SCRIPTS):
    print(json.dumps({"success": False, "error": "No such script"}))
else:
    entry = securitycode.entry_for(os.path.join(securitycode.SCRIPTS, filename))
    if os.environ["REQUEST_METHOD"] != "POST":
        print(json.dumps({"success": True, "protected": entry is not None}))
    else:
        code = form.getvalue("code", "")
        securitycode.save(filename, code)
        print(json.dumps({"success": True, "protected": bool(code)}))
