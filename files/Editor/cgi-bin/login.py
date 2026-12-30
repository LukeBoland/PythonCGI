#!/usr/bin/python3
# The server lets this script through without a session.

import cgi
import os
import time

import pycgi_session

error = ""
form = cgi.FieldStorage()
if os.environ["REQUEST_METHOD"] == "POST":
    cookie = f"{pycgi_session.COOKIE}=%s; Path=/; HttpOnly; SameSite=Strict"
    if form.getvalue("logout"):
        pycgi_session.logout(os.environ.get("HTTP_COOKIE", ""))
        print("Set-Cookie: " + cookie % "" + "; Max-Age=0")
    else:
        token = pycgi_session.login(form.getvalue("password", ""))
        if token:
            print("Set-Cookie: " + cookie % token)
            # http.server always answers 200 for CGI, so redirect from the page
            print("Content-Type: text/html\n")
            print('<!DOCTYPE html><meta http-equiv="refresh" content="0;url=../"><a href="../">Continue</a>')
            raise SystemExit
        time.sleep(1)  # slows down guessing
        error = '<p role="alert">Wrong password. Try again.</p>'

print("Cache-Control: no-store")
print("Content-Type: text/html\n")
print(f"""<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Log in - PythonCGI</title>
    <link rel="icon" href="../favicon.svg" type="image/svg+xml">
    <link rel="stylesheet" href="../ui.css">
</head>
<body class="login">
    <form method="post" action="login.py">
        <img src="../favicon.svg" alt="" width="96" height="96">
        <h1>PythonCGI</h1>
        {error}
        <label for="password">Password</label>
        <input type="password" id="password" name="password" autocomplete="current-password" required autofocus>
        <button type="submit">Log in</button>
    </form>
</body>
</html>""")
