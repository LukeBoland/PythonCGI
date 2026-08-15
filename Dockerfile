# Dockerfile created by Luke Boland
# Date: 2025-10-05
# Description: A lightweight Docker image to run CGI Python Scripts using legacy-cgi.

# 1) Start with a lightweight uv image based on Debian Bookworm slim
FROM ghcr.io/astral-sh/uv:bookworm-slim

# 2) Install necessary packages and create directories
RUN     apt-get update && \
        apt-get install -y --no-install-recommends \
                nano \
                curl \
                bash \
                pip \
                cron \
                wget && \
        mkdir -p /app/staging && \
        mkdir -p /var/spool/cron/crontabs && \
        pip install legacy-cgi --root-user-action=ignore --break-system-packages

# 3) Copy necessary files into the image
COPY files/runserver.sh  /usr/share/misc/runserver.sh
COPY files/server.py     /usr/lib/python3.11/http/server.py
COPY files/cron.tab      /var/spool/cron/crontabs/root
COPY files/Editor/       /app/staging

# 4) CHMOD the scripts to be executable
RUN chmod +x /usr/share/misc/runserver.sh    

# 5) Set crontab file permissions and ownership
RUN chown root:crontab /var/spool/cron/crontabs/root && \
    chmod 600 /var/spool/cron/crontabs/root

# 6) Expose necessary ports and set the default command
EXPOSE 8000/tcp
VOLUME /var/www/html

CMD ["/bin/bash", "-c", "/usr/share/misc/runserver.sh"]