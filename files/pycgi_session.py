"""Login sessions for the management pages and scripts."""
import hashlib
import http.cookies
import json
import os
import secrets
import time

import securitycode

WEB = "/var/www/html"
PAGES = "/app/staging"  # the image's own copy tells us which pages are ours
PASSWORD = securitycode.DATA + "/password.json"
SESSIONS = "/home/pycgi/sessions"  # one empty file per session, named by token hash
COOKIE = "pycgi_session"
IDLE_SECONDS = 12 * 3600


def setup():
    """Called at container start: store PYCGI_PASSWORD, or generate a password once."""
    password = os.environ.get("PYCGI_PASSWORD")
    if not password:
        if os.path.exists(PASSWORD):
            return
        password = secrets.token_urlsafe(12)
        print("Generated login password:", password)
        print("To choose your own, start the container with -e PYCGI_PASSWORD=...")
    with open(PASSWORD + ".tmp", "w") as f:
        json.dump(securitycode.make_entry(password), f)
    os.chmod(PASSWORD + ".tmp", 0o600)
    os.replace(PASSWORD + ".tmp", PASSWORD)


def _file(token):
    return os.path.join(SESSIONS, hashlib.sha256(token.encode()).hexdigest())


def _token(cookie_header):
    try:
        morsel = http.cookies.SimpleCookie(cookie_header).get(COOKIE)
    except http.cookies.CookieError:
        return ""
    return morsel.value if morsel else ""


def login(password):
    """Return a new session token, or None if the password is wrong."""
    with open(PASSWORD) as f:
        if not securitycode.matches(json.load(f), password):
            return None
    os.makedirs(SESSIONS, mode=0o700, exist_ok=True)
    for entry in os.scandir(SESSIONS):
        if entry.stat().st_mtime < time.time() - IDLE_SECONDS:
            os.unlink(entry.path)
    token = secrets.token_urlsafe(32)
    open(_file(token), "w").close()
    return token


def logout(cookie_header):
    try:
        os.unlink(_file(_token(cookie_header)))
    except FileNotFoundError:
        pass


def valid(cookie_header):
    path = _file(_token(cookie_header))
    try:
        if os.stat(path).st_mtime < time.time() - IDLE_SECONDS:
            return False
        os.utime(path)
    except FileNotFoundError:
        return False
    return True


def _inside(path, folder):
    # samefile, not a name match: Windows bind mounts ignore case
    while len(path) >= len(WEB):
        if os.path.exists(path) and os.path.exists(folder) and os.path.samefile(path, folder):
            return True
        path = os.path.dirname(path)
    return False


def is_user_script(path):
    return _inside(path, securitycode.SCRIPTS)


def is_private(path):
    """True for the password, codes and backups: runserver.sh can put /data in the web folder."""
    return "/.pycgi" in path.lower() or _inside(path, securitycode.DATA)


def is_management(path):
    """True for the web root, our own pages, /cgi-bin and /logs."""
    path = path.rstrip("/")
    protected = [os.path.join(WEB, d) for d in ("cgi-bin", "logs")]
    protected += [os.path.join(WEB, f) for f in os.listdir(PAGES)
                  if f not in ("favicon.svg", "ui.css")]  # the login page uses them
    return path == WEB or any(_inside(path, p) for p in protected)


if __name__ == "__main__":
    setup()
