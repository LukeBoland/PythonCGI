#!/bin/bash
# Starts as root, then calls itself as pycgi: "prepare" before cron starts and
# "serve" after. Root must not write to files that pycgi's scripts control.
WEB=/var/www/html
DATA=$WEB/.pycgi
CRONTAB=$WEB/cgi-bin/scripts/cron.tab

same() { [ "$(sha256sum < "$1")" = "$(sha256sum < "$2")" ]; } 2>/dev/null

# Copy new and changed files from the image to the volume. Files in
# cgi-bin/scripts belong to the user and are never overwritten; any other
# file that differs is backed up first.
copy_new_files() (
    cd /app/staging || exit 1
    find . -type f -print0 | while IFS= read -r -d '' f; do
        same "$f" "$WEB/$f" && continue
        if [ -e "$WEB/$f" ]; then
            [[ $f == ./cgi-bin/scripts/* ]] && continue
            mkdir -p "$DATA/backup/$(dirname "$f")" && cp "$WEB/$f" "$DATA/backup/$f" || exit 1
        fi
        echo "  $f"
        mkdir -p "$(dirname "$WEB/$f")" && cp "$f" "$WEB/$f" || exit 1
    done
)

prepare() {
    mkdir -p $WEB/cgi-bin/scripts $WEB/logs $DATA
    if ! same /app/version $DATA/version; then
        echo "New image version detected. Copying files..."
        if copy_new_files; then
            cp /app/version $DATA/version
        else
            echo "ERROR: copying failed, will retry at next start"
        fi
    fi
    chmod +x $WEB/cgi-bin/*.py

    # Older images left a link to a crontab inside the container here
    [ -L $CRONTAB ] && rm $CRONTAB
    [ -e $CRONTAB ] || cp /app/cron.tab $CRONTAB
    # Webserver jobs saved by the first version with a login used curl
    sed -i 's|curl -fsS --retry 5 --retry-connrefused -H @/home/pycgi/.cron-header |pycgi-get |' $CRONTAB
    echo "Loading cron jobs..."
    if ! crontab $CRONTAB; then
        echo "ERROR: cron.tab is invalid, no jobs loaded. Kept a copy as cron.tab.invalid"
        cp $CRONTAB $CRONTAB.invalid
    fi

    python3 -m pycgi_session  # sets the login password

    # Lets cron's webserver jobs call scripts that have a security code
    (umask 077; echo "X-Cron-Token: $(head -c 32 /dev/urandom | sha256sum | cut -d' ' -f1)" > /home/pycgi/.cron-header)
}

serve() {
    cd $WEB
    # Process 1 ignores signals it has no trap for, so docker stop had to kill it
    trap 'trap "" TERM INT; echo "Stopping..."; kill 0; exit 0' TERM INT
    while true; do
        echo "Starting server on http://localhost:8000/"
        /usr/bin/python3 -m http.server 8000 --cgi > >(tee -a logs/server.log) 2>&1 &
        wait $!  # a trap only runs at once during wait
        echo "Server stopped. Restarting in 5 seconds..."
        sleep 5 & wait $!
    done
}

case $1 in
    prepare|serve) "$1"; exit ;;
esac

mkdir -p $WEB
find $WEB ! -user pycgi -exec chown -h pycgi: {} + || echo "WARNING: could not change ownership of some files in $WEB"
# uv caches in $HOME, and setpriv does not set it
export HOME=/home/pycgi USER=pycgi LOGNAME=pycgi
as_pycgi=(setpriv --reuid=pycgi --regid=pycgi --init-groups "$0")
"${as_pycgi[@]}" prepare
unset PYCGI_PASSWORD  # scripts inherit the environment

echo "Starting cron service..."
rm -f /var/run/crond.reboot  # otherwise @reboot jobs only run on the container's first start
service cron start
echo "#############################################################"
echo "##       Beginning basic health check diagnostics...       ##"
echo "#############################################################"
echo "Cron service status:"
service cron status
echo "#############################################################"
echo "##         End of basic health check diagnostics.          ##"
echo "## You should probably do something about any errors above ##"
echo "#############################################################"
exec "${as_pycgi[@]}" serve
