# Dockerfile created by Luke Boland
# Date: 2025-10-05
# Description: A lightweight Docker image to run CGI Python Scripts using uv.

# 1) Start with Debian Bookworm slim and add uv. The ready-made uv bookworm image
#    is no longer updated, and newer Debian versions have no cgi module in Python.
FROM debian:bookworm-slim
COPY --from=ghcr.io/astral-sh/uv:0.14 /uv /uvx /usr/local/bin/

# 2) Install necessary packages and create directories
RUN     apt-get update && \
        apt-get upgrade -y && \
        apt-get install -y --no-install-recommends \
                ca-certificates \
                nano \
                curl \
                python3 \
                python3-crontab \
                cron \
                logrotate \
                wget && \
        rm -rf /var/lib/apt/lists/* && \
        mkdir -p /app/staging

# 3) server.py is a modified copy of Debian's. If this check fails, Debian has
#    changed theirs: merge the change into files/server.py, then update the checksum.
RUN echo "31d73e6096b563192213210bbb2406cd35245ecb2313348e91fc92588ad529d8  /usr/lib/python3.11/http/server.py" | sha256sum -c

# 4) Copy necessary files into the image
COPY files/runserver.sh  /usr/share/misc/runserver.sh
COPY files/server.py     /usr/lib/python3.11/http/server.py
COPY files/securitycode.py /usr/lib/python3.11/securitycode.py
COPY files/pycgi_session.py /usr/lib/python3.11/pycgi_session.py
COPY files/logrotate.conf /etc/logrotate.d/pycgi
COPY files/cron.tab      /app/cron.tab
COPY files/Editor/       /app/staging

# 5) CHMOD the scripts to be executable (logrotate ignores group-writable config),
#    and fingerprint the files so that runserver.sh can tell when a volume needs updating
RUN chmod +x /usr/share/misc/runserver.sh && \
    chmod 644 /etc/logrotate.d/pycgi && \
    cd /app/staging && find . -type f -exec sha256sum {} + | sort > /app/version

# 6) Create the user that runs the server, scripts and cron jobs. uv needs its
#    home directory for caching. Cron's PATH has no /usr/local/bin, hence the link.
#    Without the preference, one script asking for a newer Python makes uv use that
#    for all scripts, and newer versions have no cgi module.
RUN useradd -m pycgi && \
    ln -s /usr/local/bin/uv /usr/bin/uv && \
    mkdir -p /etc/uv && echo 'python-preference = "system"' > /etc/uv/uv.toml

# 7) Hide only the cgi and cgitb deprecation warnings. Done here rather than with
#    PYTHONWARNINGS so that it also covers cron jobs, which get no such variables.
RUN echo 'import warnings; warnings.filterwarnings("ignore", ".cgi(tb)?. is deprecated", DeprecationWarning)' >> /usr/lib/python3.11/sitecustomize.py

# 8) Expose necessary ports and set the default command
EXPOSE 8000/tcp
VOLUME /var/www/html

# Only opens the port, as a real request would add a log line every time
HEALTHCHECK --start-period=30s CMD pidof cron >/dev/null && bash -c '</dev/tcp/127.0.0.1/8000'

CMD ["/bin/bash", "-c", "/usr/share/misc/runserver.sh"]
