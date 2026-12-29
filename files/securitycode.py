"""Per-script security codes: only salted hashes are stored, never the codes."""
import base64
import binascii
import hashlib
import hmac
import json
import os
import secrets

SCRIPTS = "/var/www/html/cgi-bin/scripts"
DATA = "/data"
STORE = DATA + "/codes.json"
CRON_HEADER = "/home/pycgi/.cron-header"  # written by runserver.sh at each start


def _load():
    try:
        with open(STORE) as f:
            return json.load(f)
    except FileNotFoundError:
        return {}


def _hash(code, salt):
    return hashlib.scrypt(code.encode(), salt=bytes.fromhex(salt), n=2**14, r=8, p=1).hex()


def make_entry(code):
    salt = secrets.token_hex(16)
    return {"salt": salt, "hash": _hash(code, salt)}


def entry_for(path):
    """Return the stored entry protecting this script file, or None."""
    for name, entry in _load().items():
        protected = os.path.join(SCRIPTS, name)
        # samefile, not a name match: Windows bind mounts ignore case
        if os.path.exists(protected) and os.path.samefile(protected, path):
            return entry
    return None


def matches(entry, code):
    return hmac.compare_digest(_hash(code, entry["salt"]), entry["hash"])


def request_allowed(path, headers):
    """Check the code sent as a bearer token or HTTP Basic password, or the internal cron token."""
    entry = entry_for(path)
    if entry is None:
        return True
    token = headers.get("X-Cron-Token")
    if token:
        with open(CRON_HEADER) as f:
            expected = f.read().strip().partition(": ")[2]
        if expected and hmac.compare_digest(token.encode(), expected.encode()):
            return True
    scheme, _, value = headers.get("Authorization", "").partition(" ")
    if scheme.lower() == "bearer":
        return matches(entry, value.strip())
    if scheme.lower() != "basic":
        return False
    try:
        code = base64.b64decode(value, validate=True).decode().partition(":")[2]
    except (binascii.Error, UnicodeError, ValueError):
        return False
    return matches(entry, code)


def save(name, code):
    """Set the code for a script, or remove it when code is empty."""
    codes = _load()
    if code:
        codes[name] = make_entry(code)
    else:
        codes.pop(name, None)
    tmp = STORE + ".tmp"
    with open(tmp, "w") as f:
        json.dump(codes, f, indent=2)
    os.chmod(tmp, 0o600)
    os.replace(tmp, STORE)
