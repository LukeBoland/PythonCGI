"""Shared by the CGI scripts that open files named in a request."""
import os

import securitycode

FOLDERS = {".py": securitycode.SCRIPTS, ".log": "/var/www/html/logs"}


def path_for(filename, *extensions):
    """Full path for a plain file name with an allowed extension, else None."""
    filename = filename or ""
    extension = os.path.splitext(filename)[1]
    if extension not in extensions or "/" in filename or "\0" in filename:
        return None
    return os.path.join(FOLDERS[extension], filename)
