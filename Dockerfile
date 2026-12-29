# Dockerfile created by Luke Boland
# Date: 2025-10-05
# Description: A lightweight Docker image to run CGI Python Scripts using uv.

# 1) Start with Debian Trixie slim and add uv. Python 3.15 removes the CGI server
#    that server.py is based on, so check that before moving to a newer Debian.
FROM debian:trixie-slim
COPY --from=ghcr.io/astral-sh/uv:0.14 /uv /uvx /usr/local/bin/

# 2) Install necessary packages, create the user that runs the server, scripts and
#    cron jobs, then remove what is only needed for that. Fewer packages means fewer
#    vulnerabilities. uv needs the user's home directory for caching.
#    No curl or wget: pycgi-get.py does what cron needs.
#    Python 3.13 has no cgi module. The links let uv scripts use the legacy-cgi one.
#
#    The removed packages are not used while running, but check before adding to them:
#    cron needs libsystemd0, and compiled Python packages need libstdc++6.
#    This includes apt, so add any package you need to the install list here.
RUN     apt-get update && \
        apt-get upgrade -y && \
        apt-get install -y --no-install-recommends \
                ca-certificates \
                python3 \
                python3-crontab \
                python3-legacy-cgi \
                systemd-standalone-sysusers \
                cron \
                logrotate && \
        ln -s /usr/lib/python3/dist-packages/cgi.py /usr/lib/python3/dist-packages/cgitb.py /usr/lib/python3.13/ && \
        useradd -m pycgi && \
        dpkg --purge --force-depends --force-remove-essential --force-remove-protected \
                apt libapt-pkg7.0 sqv debian-archive-keyring libhogweed6t64 libnettle8t64 liblz4-1 libxxhash0 libseccomp2 \
                passwd login login.defs adduser libsemanage2 libsemanage-common libsepol2 libbsd0 \
                python3-croniter python3-dateutil python3-tz python3-pytz \
                systemd-standalone-sysusers openssl mount && \
        dpkg --purge --force-depends --force-remove-essential --force-remove-protected debconf perl-base diffutils tar && \
        rm -rf /var/lib/apt /var/cache/apt /etc/cron.daily/dpkg && \
        mkdir -p /app/staging /data

# 3) server.py is a modified copy of Debian's. If this check fails, Debian has
#    changed theirs: merge the change into files/server.py, then update the checksum.
RUN echo "253cc04a379f2a42dc72c33a9a67218ecda13b54995b72c3f59e83d1abe8e9a3  /usr/lib/python3.13/http/server.py" | sha256sum -c

# 4) Copy necessary files into the image
COPY files/runserver.sh  /usr/share/misc/runserver.sh
COPY files/server.py     /usr/lib/python3.13/http/server.py
COPY files/securitycode.py /usr/lib/python3.13/securitycode.py
COPY files/pycgi_session.py /usr/lib/python3.13/pycgi_session.py
COPY files/pycgi-get.py  /usr/bin/pycgi-get
COPY files/logrotate.conf /etc/logrotate.d/pycgi
COPY files/cron.tab      /app/cron.tab
COPY files/Editor/       /app/staging

# 5) CHMOD the scripts to be executable (logrotate ignores group-writable config),
#    and fingerprint the files so that runserver.sh can tell when a volume needs updating
RUN chmod +x /usr/share/misc/runserver.sh /usr/bin/pycgi-get /app/staging/cgi-bin/scripts/*.py && \
    chmod 644 /etc/logrotate.d/pycgi && \
    cd /app/staging && find . -type f -exec sha256sum {} + | sort > /app/version

# 6) Set up uv. Cron's PATH has no /usr/local/bin, hence the link.
#    Without the preference, one script asking for a newer Python makes uv use that
#    for all scripts, and newer versions have no cgi module.
RUN ln -s /usr/local/bin/uv /usr/bin/uv && \
    mkdir -p /etc/uv && echo 'python-preference = "system"' > /etc/uv/uv.toml

# 7) Hide the deprecation warning about the CGI server we are using on purpose
RUN echo 'import warnings; warnings.filterwarnings("ignore", ".http.server.CGIHTTPRequestHandler. is deprecated", DeprecationWarning)' >> /usr/lib/python3.13/sitecustomize.py

# 8) Expose necessary ports and set the default command
#    Map volumes to /var/www/html/cgi-bin/scripts and /data. They are not declared
#    with VOLUME: Docker would then hide the scripts of anyone still mapping
#    /var/www/html, and runserver.sh could not tell whether /data is mapped.
EXPOSE 8000/tcp

# Only opens the port, as a real request would add a log line every time
HEALTHCHECK --start-period=30s CMD pidof cron >/dev/null && bash -c '</dev/tcp/127.0.0.1/8000'

CMD ["/bin/bash", "-c", "/usr/share/misc/runserver.sh"]
