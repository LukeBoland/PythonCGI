#!/usr/bin/python3

import json
import cgi
import cgitb
import scriptfiles
cgitb.enable()  # Enable debugging

form = cgi.FieldStorage()
file_path = scriptfiles.path_for(form.getvalue("filename"), ".py")
print("Content-Type: application/json\n")
if file_path:
    try:
        with open(file_path, 'x') as f:
            f.write("#!/usr/bin/env -S uv run --script\n\n")
            f.write("# /// script\n")
            f.write("# dependencies = [\n")
            f.write("#   \"requests<3\",\n")
            f.write("#   \"rich\",\n")
            f.write("# ]\n")
            f.write("# ///\n")
        print(json.dumps({"success": True}))
    except FileExistsError:
        print(json.dumps({"success": False, "error": "File already exists"}))
    except Exception as e:
        print(json.dumps({"success": False, "error": str(e)}))
else:
    print(json.dumps({"success": False, "error": "Invalid file name"}))
