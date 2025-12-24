#!/usr/bin/env -S uv run --script

import cgi
import cgitb

cgitb.enable()  # Enable debugging

print("Content-Type: text/html\n")
print("""
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <title>Python CGI Landing Page</title>
    <style>
        body { font-family: Arial, sans-serif; margin: 2em; background: #f9f9f9; }
        .container { background: #fff; padding: 2em; border-radius: 8px; box-shadow: 0 2px 8px #ccc; }
        h1 { color: #333; }
    </style>
</head>
<body>
    <div class="container">
        <h1>Welcome to the Python CGI Landing Page!</h1>
        <p>This page is served using a Python CGI script.</p>
        <p>If you see this message, your CGI setup is working correctly.</p>
    </div>
</body>
</html>
""")