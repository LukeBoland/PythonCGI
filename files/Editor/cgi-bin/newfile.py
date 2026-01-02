#!/usr/bin/env -S uv run --script

import json
import os
import stat
import cgi
import cgitb
cgitb.enable()  # Enable debugging

form = cgi.FieldStorage()
filename = form.getvalue("filename")
print("Content-Type: application/json\n")
if filename:
    try:
        files_dir = os.path.join(os.path.dirname(__file__), 'scripts')
        file_path = os.path.join(files_dir, filename)
        with open(file_path, 'w') as f:
            f.write("#!/usr/bin/env -S uv run --script\n\n")
            f.write("# /// script\n")
            f.write("# dependencies = [\n")
            f.write("#   \"requests<3\",\n")
            f.write("#   \"rich\",\n")
            f.write("# ]\n")
            f.write("# ///\n")
        print(json.dumps({"success": True}))
    except Exception as e:
        print(json.dumps({"success": False, "error": str(e)}))
else:
    print(json.dumps({"success": False, "error": "No filename provided"}))
