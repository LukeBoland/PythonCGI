#!/bin/bash
echo "Starting cron service..."
service cron start
echo "#############################################################"
echo "##       Beginning basic health check diagnostics...       ##"
echo "#############################################################"
echo "Cron service status:"
service cron status
echo "Checking crontab file syntax:"
crontab -n /var/spool/cron/crontabs/root 2>&1 | tee /dev/null
echo "#############################################################"
echo "##         End of basic health check diagnostics.          ##"
echo "## You should probably do something about any errors above ##"
echo "#############################################################"
cd /var/www/html
echo "Feel free to ignore Deprecation Warnings from server.py"
echo "It seems that Python believes that CGI is a legacy technology :)"
while true; do
    echo "Starting server on http://localhost:8000/"
    /usr/bin/python3 -m http.server 8000 --cgi 2>&1 | tee -a logs/server.log
    echo "Server stopped. Restarting in 5 seconds..."
    sleep 5
done
