#!/usr/bin/env -S uv run --script
import cgi
import cgitb
cgitb.enable()
form = cgi.FieldStorage()
name = form.getvalue("name", "World")
print("Content-Type: text/html")
print()
print(f"<html><body><h1>Hello, {name}!</h1></body></html>")