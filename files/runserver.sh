#!/bin/bash
# Starts as root, then calls itself as pycgi: "prepare" before cron starts and
# "serve" after. Root must not write to files that pycgi's scripts control.
WEB=/var/www/html
SCRIPTS=$WEB/cgi-bin/scripts
DATA=/data  # logs, cron jobs, password and security codes
CRONTAB=$DATA/cron.tab

same() { [ "$(sha256sum < "$1")" = "$(sha256sum < "$2")" ]; } 2>/dev/null

# Copy new and changed files from the image to the volume. Files in
# cgi-bin/scripts belong to the user and are never overwritten; any other
# file that differs is backed up first.
copy_new_files() (
    cd /app/staging || exit 1
    find . -type f -print0 | while IFS= read -r -d '' f; do
        same "$f" "$WEB/$f" && continue
        # A recreated container needs its pages again, but not deleted examples
        [[ $f == ./cgi-bin/scripts/* && ( -e $WEB/$f || -z $new ) ]] && continue
        if [ -e "$WEB/$f" ]; then
            mkdir -p "$DATA/backup/$(dirname "$f")" && cp "$WEB/$f" "$DATA/backup/$f" || exit 1
        fi
        echo "  $f"
        mkdir -p "$(dirname "$WEB/$f")" && cp "$f" "$WEB/$f" || exit 1
    done
)

# Move to a new place unless something is there, never leaving a partial copy
adopt() {
    [ -e "$1" ] && [ ! -e "$2" ] || return 0
    rm -rf "$2.tmp" && cp -a "$1" "$2.tmp" && mv -T "$2.tmp" "$2" && rm -rf "$1"
}

# Volumes used to hold all of /var/www/html
convert_old_volume() (
    shopt -s dotglob nullglob
    for old in $SCRIPTS/.pycgi $WEB/.pycgi; do
        [ -d $old ] && ! [ $old -ef $DATA ] || continue
        for f in $old/*; do adopt "$f" "$DATA/${f##*/}" || exit 1; done
        rmdir $old
    done
    # One that is now mapped to the scripts folder: the management scripts in it
    # would be public, so move everything but the user's scripts away
    if [ -e $SCRIPTS/cgi-bin/savefile.py ]; then
        echo "Converting the volume: keeping the scripts, moving other files to old-web"
        [ -L $SCRIPTS/logs ] && rm $SCRIPTS/logs
        adopt $SCRIPTS/logs $DATA/logs || exit 1
        mkdir -p $DATA/old-web
        for f in $SCRIPTS/*; do
            [ "$f" -ef $DATA ] && continue
            adopt "$f" "$DATA/old-web/${f##*/}" || exit 1
        done
        [ ! -e $SCRIPTS/cgi-bin ] || exit 1
    fi
    for f in $DATA/old-web/cgi-bin/scripts/*; do
        [ -L "$f" ] || adopt "$f" "$SCRIPTS/${f##*/}" || exit 1
    done
    [ -L $WEB/logs ] || adopt $WEB/logs $DATA/logs || exit 1
    [ -L $SCRIPTS/cron.tab ] && rm $SCRIPTS/cron.tab  # to a crontab inside an old container
    adopt $SCRIPTS/cron.tab $CRONTAB
)

prepare() {
    mkdir -p $SCRIPTS
    convert_old_volume || { echo "ERROR: could not convert the volume"; return 1; }
    mkdir -p $DATA/logs
    [ -e $WEB/logs ] || ln -sfn $DATA/logs $WEB/logs

    new=
    same /app/version $DATA/version || new=1
    if [ $new ] || [ ! -e $WEB/index.html ]; then
        echo "Copying files from the image..."
        if copy_new_files; then
            cp /app/version $DATA/version
        else
            echo "ERROR: copying failed, will retry at next start"
        fi
    fi
    chmod +x $WEB/cgi-bin/*.py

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
# Without a volume for /data, use one that is there: losing the security codes
# would make the scripts public
if ! mountpoint -q /data; then
    for d in $SCRIPTS $WEB; do
        mountpoint -q $d || continue
        echo "WARNING: /data is not mapped to a volume. Using $d/.pycgi instead"
        mkdir -p $d/.pycgi
        [ -L /data ] || rmdir /data
        ln -sfn $d/.pycgi /data
        break
    done
fi
find $WEB $DATA ! -user pycgi -exec chown -h pycgi: {} + || echo "WARNING: could not change ownership of some files in $WEB or $DATA"
# uv caches in $HOME, and setpriv does not set it
export HOME=/home/pycgi USER=pycgi LOGNAME=pycgi
as_pycgi=(setpriv --reuid=pycgi --regid=pycgi --init-groups "$0")
"${as_pycgi[@]}" prepare || exit 1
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
