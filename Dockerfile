# Dockerfile created by Luke Boland
# Date: 2025-10-05
# Description: A lightweight Docker image to run CGI Python Scripts using legacy-cgi.

# 1) Start with a lightweight uv image based on Debian Bookworm slim
FROM ghcr.io/astral-sh/uv:bookworm-slim

# 2) Install necessary packages and set permissions
RUN     apt-get update && \
        apt-get install -y --no-install-recommends \
                nano \
                curl \
                bash \
                pip \
                cron \
                wget && \
        mkdir -p /var/www/html/cgi-bin/scripts && \
        mkdir -p /var/spool/cron/crontabs/ && \
        pip install legacy-cgi --root-user-action=ignore --break-system-packages

# 3) Copy necessary files into the image
COPY files/runserver.sh /usr/share/misc/runserver.sh
COPY files/Editor/index.html /var/www/html/index.html
COPY files/index.py /var/www/html/cgi-bin/index.py
COPY files/index.py /var/www/html/cgi-bin/scripts/index.py
COPY files/server.py /usr/lib/python3.11/http/server.py
COPY files/Editor/getfiles.py /var/www/html/cgi-bin/getfiles.py
COPY files/Editor/setfile.py /var/www/html/cgi-bin/setfile.py
COPY files/Editor/getfile.py /var/www/html/cgi-bin/getfile.py
COPY files/Editor/savefile.py /var/www/html/cgi-bin/savefile.py
COPY files/Editor/newfile.py /var/www/html/cgi-bin/newfile.py
COPY files/Editor/cron.tab /var/spool/cron/crontabs/root
COPY files/Editor/getcron.py /var/www/html/cgi-bin/getcron.py
COPY files/Editor/cron.html /var/www/html/cron.html
COPY files/Editor/togglecron.py /var/www/html/cgi-bin/togglecron.py

# 4) CHMOD the scripts to be executable
RUN chmod +x /usr/share/misc/runserver.sh && \
    chmod +x /var/www/html/cgi-bin/index.py && \
    chmod +x /var/www/html/cgi-bin/getfiles.py && \
    chmod +x /var/www/html/cgi-bin/setfile.py && \
    chmod +x /var/www/html/cgi-bin/getfile.py && \
    chmod +x /var/www/html/cgi-bin/savefile.py && \
    chmod +x /var/www/html/cgi-bin/newfile.py && \
    chmod +x /var/www/html/cgi-bin/getcron.py && \
    chmod +x /var/www/html/cgi-bin/togglecron.py

# 5) Set crontab file permissions and ownership
RUN chown root:crontab /var/spool/cron/crontabs/root && \
    chmod 600 /var/spool/cron/crontabs/root && \
    touch /var/log/cron.log && \
    ln -s /var/spool/cron/crontabs/root /var/www/html/cgi-bin/scripts/cron.tab && \
    ln -s /var/log/cron.log /var/www/html/cron.log

# 6) Expose necessary ports and set the default command
EXPOSE 8000/tcp
EXPOSE 8000/udp
VOLUME /var/www/html

CMD ["/bin/bash", "-c", "/usr/share/misc/runserver.sh"]