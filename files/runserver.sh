#!/bin/bash
service cron start
service cron status
cd /var/www/html
echo "Feel free to ignore Deprecation Warnings from server.py"
echo "It seems that Python believes that CGI is a legacy technology :)"
while true; do
    echo "Starting server on http://localhost:8000/"
    /usr/bin/python3 -m http.server 8000 --cgi
    echo "Server stopped. Restarting in 5 seconds..."
    sleep 5
done
