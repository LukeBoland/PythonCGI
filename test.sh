#!/bin/bash
# Builds the image and checks it end to end. Needs Docker; takes about 2 minutes.
# Publishes on 127.0.0.1:18765 and removes everything it created.
export MSYS_NO_PATHCONV=1
cd "$(dirname "$0")" || exit 1
N=pycgi-test V=pycgi-test-vol D=pycgi-test-data I=pycgi-test:tmp B=http://127.0.0.1:18765
S=/var/www/html/cgi-bin/scripts
BOTH="-v $V:$S -v $D:/data"
fails=0
cleanup() { docker rm -f $N; docker volume rm $V $D; docker rmi $I; }
trap 'cleanup >/dev/null 2>&1' EXIT
check() { if [[ $2 == *"$3"* ]]; then echo "ok   $1"; else echo "FAIL $1: wanted '$3', got '${2:0:300}'"; fails=1; fi; }
in_c() { docker exec $N sh -c "$1"; }
as_user() { docker exec -u pycgi $N sh -c "$1"; }
start() {
    docker rm -f $N >/dev/null 2>&1
    docker run -d --name $N -p 127.0.0.1:18765:8000 -e PYCGI_PASSWORD=test-password ${1:-$BOTH} $I >/dev/null || exit 1
    for _ in $(seq 40); do curl -s $B/ >/dev/null && { login; return; }; sleep 0.5; done
    echo "FAIL server did not start"; docker logs $N; exit 1
}
login() { COOKIE=$(curl -s -i -d "password=${1:-test-password}" $B/cgi-bin/login.py | sed -n 's/^Set-Cookie: \([^;]*\).*/\1/p'); }
admin() { curl -s -m 60 -b "$COOKIE" "$@"; }
status() { curl -s -m 60 -w '\n%{http_code}' "$@" | tail -n 1; }
add_job() { admin --data-urlencode "schedule=$1" --data-urlencode "command=$2" -d "comment=$3" $B/cgi-bin/savecron.py; }

docker build -q -t $I . >/dev/null || exit 1

# A volume from the version that mapped all of /var/www/html, with a linked crontab from
# before that, a changed editor page and the user's own version of an example
old_volume() {
    docker rm -f $N >/dev/null 2>&1; docker volume rm $V $D >/dev/null 2>&1
    docker run --rm -v $V:/v --entrypoint sh $I -c "mkdir -p /v/cgi-bin/scripts /v/.pycgi /v/logs
        cp /app/staging/cgi-bin/*.py /v/cgi-bin; chmod 755 /v/cgi-bin/*.py
        cp /app/cron.tab /v/cgi-bin/scripts/cron.tab
        echo '@yearly true # {\"jobID\": \"old\"}' >> /v/cgi-bin/scripts/cron.tab
        $1
        echo '{\"old.py\": {}}' > /v/.pycgi/codes.json; echo x > /v/.pycgi/version
        echo old > /v/logs/old.log; echo mine > /v/mine.css
        echo OLD_PAGE > /v/index.html; echo MINE > /v/cgi-bin/scripts/Example_2.py"
}
kept() {
    check "$1: scripts kept" "$(in_c "cat $S/Example_2.py")" "MINE"
    check "$1: codes kept" "$(in_c 'cat /data/codes.json')" "old.py"
    check "$1: logs kept" "$(admin $B/logs/old.log)" "old"
    check "$1: cron jobs loaded" "$(in_c 'crontab -u pycgi -l')" "@yearly true"
    check "$1: pages are there" "$(admin $B/)" "<title>"
}
old_volume "ln -sf /var/spool/cron/crontabs/root /v/cgi-bin/scripts/cron.tab"
start "-v $V:/var/www/html"
check "old link to a crontab replaced" "$(in_c 'cat /data/cron.tab')" "843275j"

old_volume
start "-v $V:/var/www/html"
kept "old mapping"
check "update backs up old page" "$(in_c 'cat /data/backup/index.html')" "OLD_PAGE"
check "update adds missing files" "$(in_c "ls $S")" "Example_1.py"
check ".pycgi is not served" "$(status $B/.pycgi/version)" "404"
in_c "echo USER_EDIT > /var/www/html/logs.html; rm $S/Example_1.py"; docker restart -t 1 $N >/dev/null; sleep 2
check "no copying without a new image" "$(in_c 'cat /var/www/html/logs.html')" "USER_EDIT"
start "-v $V:$S"
kept "scripts mapped only"
check "deleted example stays deleted" "[$(in_c "ls $S | grep -c Example_1")]" "[0]"
for p in .pycgi/codes.json .PYCGI/codes.json %2epycgi/old-web/cgi-bin/getfiles.py .pycgi/old-web/cgi-bin/savefile.py; do
    check "$p is not served" "$(status $B/cgi-bin/scripts/$p) $(status -d x=1 $B/cgi-bin/scripts/$p)" "404 404"
done
start
kept "data mapped later"

old_volume
start
kept "old volume, new mapping"
check "only scripts left in the scripts folder" "$(in_c "ls -A $S" | tr '\n' ' ')." "Example_1.py Example_2.py index.py ."
check "other files moved" "$(in_c 'cat /data/old-web/mine.css')" "mine"
check "old editor scripts are not public" "$(status $B/cgi-bin/scripts/cgi-bin/savefile.py)" "404"
check "data folder is not served" "$(status $B/data/codes.json)[$(curl -s --path-as-is $B/../../../data/codes.json $B/%2e%2e/%2e%2e/%2e%2e/data/codes.json $B/logs/../../data/codes.json | grep -c old.py)]" "404[0]"

in_c "cat > $S/probe.py <<'P'
#!/usr/bin/env -S uv run --script
# /// script
# dependencies = [\"six\"]
# ///
import os, sys, six, cgi
f = cgi.FieldStorage()
print('Content-Type: text/plain\n')
print('password visible:', 'PYCGI_PASSWORD' in os.environ)
print('user', os.getuid(), 'home', os.environ['HOME'])
with open('/tmp/ran', 'a') as out:
    print(sys.argv[1:], f.getvalue('args'), file=out)
P
chmod 755 $S/probe.py; chown pycgi $S/probe.py"
uid=$(in_c 'id -u pycgi')
check "example script runs" "$(curl -s "$B/cgi-bin/scripts/Example_1.py?name=Test")" "Hello, Test!"
check "uv script with a dependency, not root" "$(curl -s -m 60 $B/cgi-bin/scripts/probe.py)" "user $uid home /home/pycgi"
check "no server process is root" "$(in_c 'for p in /proc/[0-9]*; do grep -qa http.server $p/cmdline && stat -c %U $p; done | sort -u')" "pycgi"

set_code() { admin -d filename=probe.py -d "code=$1" $B/cgi-bin/setcode.py; }
P=$B/cgi-bin/scripts/probe.py
check "set code" "$(set_code s3cret)" '"success": true'
check "no code refused" "$(status $P)" "401"
check "wrong code refused" "$(status -u :nope $P)" "401"
check "malformed header refused" "$(status -H 'Authorization: Basic !!' $P)" "401"
check "wrong cron token refused" "$(status -H 'X-Cron-Token: x' $P)" "401"
check "path tricks refused" "$(status --path-as-is $B/cgi-bin/x/..//scripts/%70robe.py/extra)" "401"
check "POST without code refused" "$(status -d a=b $P)" "401"
check "right code runs" "$(curl -s -u :s3cret $P)" "user $uid"
check "other scripts unaffected" "$(status $B/cgi-bin/scripts/Example_1.py)" "200"
check "bearer token runs" "$(curl -s -H 'Authorization: Bearer s3cret' $P)" "user $uid"
check "wrong bearer token refused" "$(status -H 'Authorization: Bearer nope' $P)" "401"
check "empty bearer token refused" "$(status -H 'Authorization: Bearer ' $P)" "401"
check "regenerate" "$(set_code newer)" '"success": true'
check "old token stops working" "$(status -H 'Authorization: Bearer s3cret' $P)" "401"
set_code s3cret >/dev/null
check "code is not stored readable" "$(in_c 'grep -c s3cret /data/codes.json /data/logs/server.log')" "codes.json:0"
check "codes for unknown files refused" "$(admin -d filename=../getcron.py -d code=x $B/cgi-bin/setcode.py)" "No such script"

for page in / /index.html //cron.html /logs/server.log /logs/ /about.html; do
    check "login needed for $page" "$(status --path-as-is $B$page)" "303"
done
for f in savefile getfile getfiles newfile setfile setcode savecron getcron deletecron togglecron healthcheck; do
    check "login needed for $f.py" "$(status $B/cgi-bin/$f.py)" "401"
done
check "login needed via path tricks" "$(status --path-as-is $B/cgi-bin/scripts/../%67etcron.py)" "401"
check "favicon needs no login" "$(curl -s -i $B/favicon.svg)" "image/svg+xml"
check "login page style needs no login" "$(curl -s -i $B/ui.css)" "text/css"
check "pages are not cached without asking" "$(admin -i $B/ui.js)" "Cache-Control: no-cache"
check "pages load nothing from other sites" "[$(in_c 'cd /app/staging && grep -rnE "(src=|<link[^>]*href=|url\(|import |fetch\()[^>]*https?://" *.html *.js *.css cgi-bin/login.py')]" "[]"
check "forged cookie refused" "$(status -b pycgi_session=x $B/cgi-bin/getcron.py)" "401"
check "session works" "$(status -b "$COOKIE" $B/cgi-bin/getcron.py)" "200"
check "cross-site request refused" "$(status -b "$COOKIE" -H 'Sec-Fetch-Site: same-site' $B/cgi-bin/getcron.py)" "403"
in_c 'echo hi > /var/www/html/mine.txt'
check "user's own files stay public" "$(status $B/mine.txt)" "200"
old=$COOKIE; login wrong
check "wrong password gives no session" "[$COOKIE]" "[]"
login; admin -d logout=1 $B/cgi-bin/login.py >/dev/null
check "logout ends the session" "$(status -b "$COOKIE" $B/cgi-bin/getcron.py)" "401"
COOKIE=$old
in_c 'touch -d "13 hours ago" /home/pycgi/sessions/*'
check "idle session expires" "$(status -b "$COOKIE" $B/cgi-bin/getcron.py)" "401"
login
check "scripts cannot see the password" "$(curl -s -u :s3cret $P)" "password visible: False"

# Commands exactly as cron.html builds them
in_c 'rm -f /tmp/ran'
CURL="pycgi-get 'http://localhost:8000/cgi-bin/scripts/probe.py?args="
OLDCURL="curl -fsS --retry 5 --retry-connrefused -H @/home/pycgi/.cron-header 'http://localhost:8000/cgi-bin/scripts/probe.py?args=old'"
check "add shell job" "$(add_job '* * * * *' "'$S/probe.py' via-shell" one)" "Job created"
check "add webserver job" "$(add_job '* * * * *' "${CURL}via%20curl'" two)" "Job created"
check "add job in the old curl form" "$(add_job '@yearly' "$OLDCURL" four)" "Job created"
check "add boot job" "$(add_job '@reboot' "${CURL}at%20boot'" three)" "Job created"
check "bad schedule reported" "$(add_job 'x y' true bad)" "Error"
as_user "(crontab -l; echo '0 0 1 1 * true') | crontab -"
check "toggle works beside hand-written job" "$(admin -d jobID=843275j $B/cgi-bin/togglecron.py)" "enabled: False"
check "file name outside folder refused: save" "$(status -b "$COOKIE" -d 'filename=../x.py&content=x' $B/cgi-bin/savefile.py)" "400"
check "file name outside folder refused: absolute" "$(status -b "$COOKIE" -d 'filename=/tmp/x.py&content=x' $B/cgi-bin/savefile.py)" "400"
check "file name outside folder refused: read" "$(status -b "$COOKIE" "$B/cgi-bin/getfile.py?filename=/var/log/dpkg.log")" "404"
check "file name outside folder refused: new" "$(admin -d filename=../x.py $B/cgi-bin/newfile.py)" "Invalid file name"
check "file name outside folder refused: enable" "$(status -b "$COOKIE" -d 'filename=../getcron.py&action=disable' $B/cgi-bin/setfile.py)" "400"
check "missing file is 404" "$(status -b "$COOKIE" "$B/cgi-bin/getfile.py?filename=nope.py")" "404"
check "new file" "$(admin -d filename=n.py $B/cgi-bin/newfile.py)" '"success": true'
check "new file never overwrites" "$(admin -d filename=n.py $B/cgi-bin/newfile.py)" "already exists"
admin -d 'filename=n.py&content=' $B/cgi-bin/savefile.py >/dev/null
check "file can be emptied" "$(in_c "stat -c %s $S/n.py")" "0"
check "scripts folder runs index.py" "$(curl -s $B/cgi-bin/scripts/)" "Python CGI Landing Page"
in_c 'mkdir /var/www/html/d; echo SECRET > /var/www/html/d/index.py'
check "index.py elsewhere is not a page" "[$(curl -s $B/d/ | grep -c SECRET)]" "[0]"
docker exec -i $N sh -c "cat > $S/r.sh; chmod 755 $S/r.sh" <<'P'
#!/bin/sh
case $QUERY_STRING in
  status) printf 'Content-Type: text/plain\r\nStatus: 418 Teapot\r\nX-A: b\r\n\r\nbody\n\nStatus: 200 kept' ;;
  empty) exit 3 ;;
  background) printf 'Content-Type: text/plain\n\nstarted'; sleep 30 & ;;
  stream) printf 'Content-Type: text/plain\n\nfirst\n'; sleep 4; echo last ;;
  big) printf 'Content-Type: application/octet-stream\n\n'; head -c 5000000 /dev/zero ;;
esac
P
R=$B/cgi-bin/scripts/r.sh
out=$(curl -s -i "$R?status")
check "script sets status" "$out" "418 Teapot"
check "script keeps other headers" "$out" "X-A: b"
check "script body untouched" "$out" "Status: 200 kept"
check "crashed script is 500" "$(status "$R?empty")" "500"
in_c "echo 'no shebang' > $S/bad.py; chmod 755 $S/bad.py"
check "script that cannot start is 500" "$(status $B/cgi-bin/scripts/bad.py)" "500"
for i in $(seq 30); do curl -s "$B/cgi-bin/scripts/r.sh?big" | wc -c & done | sort | uniq -c > /tmp/pycgi-parallel.$$
check "30 requests at once" "$(cat /tmp/pycgi-parallel.$$)" "30 5000000"; rm -f /tmp/pycgi-parallel.$$
check "no zombie processes" "[$(in_c 'cat /proc/[0-9]*/stat 2>/dev/null | grep -c ") Z "')]" "[0]"
check "background process does not hang request" "$(curl -s -m 5 "$R?background" && echo ' done')" "started done"
check "output streams" "$(curl -s -N -m 2 "$R?stream")" "first"
check "large output complete" "$(curl -s "$R?big" | wc -c)" "5000000"
in_c 'head -c 11000000 /dev/zero > /var/www/html/logs/big.log; chown pycgi /var/www/html/logs/big.log; /etc/cron.daily/logrotate'
curl -s $B/cgi-bin/scripts/Example_1.py >/dev/null
check "no cgi warnings in the log" "[$(in_c 'grep -ci "deprecat" /var/www/html/logs/server.log')]" "[0]"
check "no cgi warnings from cron" "[$(docker exec -u pycgi -e PATH=/usr/bin:/bin $N $S/Example_1.py 2>&1 | grep -c deprecated)]" "[0]"
check "other warnings still shown" "$(in_c 'python3 -W default -c "import warnings; warnings.warn(1*str(7), DeprecationWarning)" 2>&1')" "DeprecationWarning: 7"
check "big log rotated" "$(in_c 'stat -c %s /var/www/html/logs/big.log /var/www/html/logs/big.log.1' | tr '\n' ' ')" "0 11000000"
check "cron token stays inside" "$(as_user "pycgi-get http://example.com/ 2>&1")" "only calls"
check "no unneeded programs" "[$(in_c 'command -v curl wget perl apt tar openssl passwd')]" "[]"
check "no broken libraries" "[$(in_c 'find /usr/bin /usr/sbin /usr/lib -type f \( -perm /111 -o -name "*.so*" \) -exec ldd {} + 2>/dev/null | grep "not found" | sort -u')]" "[]"
check "Python modules load" "$(in_c 'python3 -c "import sqlite3, ssl, pyexpat, ctypes, lzma, bz2, zoneinfo, readline; print(1)"')" "1"
check "compiled package loads" "$(as_user 'uv run --no-project --with ujson python -c "import ujson; print(ujson.dumps([7]))" 2>&1')" "[7]"
check "health check" "$(admin $B/cgi-bin/healthcheck.py)" "cron is running"
for _ in $(seq 75); do [ "$(in_c 'grep -c via /tmp/ran 2>/dev/null')" -ge 2 ] 2>/dev/null && break; sleep 1; done
check "shell job ran" "$(in_c 'cat /tmp/ran')" "via-shell"
check "webserver job ran past the code" "$(in_c 'cat /tmp/ran')" "via curl"

start
jobs=$(in_c 'crontab -u pycgi -l')
check "old curl job converted" "$jobs" "@yearly pycgi-get 'http://localhost:8000/cgi-bin/scripts/probe.py?args=old'"
check "jobs survive recreation" "$jobs" "via-shell"
check "disabled job stays disabled" "$jobs" '# * * * * * echo "Yo mama"'
check "code survives recreation" "$(status $P)" "401"
for _ in $(seq 20); do in_c 'grep -q boot /tmp/ran 2>/dev/null' && break; sleep 1; done
check "boot job ran" "$(in_c 'cat /tmp/ran')" "at boot"
check "docker health" "$(for _ in $(seq 40); do h=$(docker inspect -f '{{.State.Health.Status}}' $N); [ $h = healthy ] && break; sleep 1; done; echo $h)" "healthy"
docker stop $N >/dev/null
check "stops cleanly" "code $(docker inspect -f '{{.State.ExitCode}}' $N)." "code 0."
docker start $N >/dev/null; sleep 1
in_c 'rm /tmp/ran'; docker restart -t 1 $N >/dev/null
for _ in $(seq 20); do in_c 'grep -q boot /tmp/ran 2>/dev/null' && break; sleep 1; done
check "boot job ran after restart" "$(in_c 'cat /tmp/ran')" "at boot"
check "code can be removed" "$(set_code '')" '"protected": false'
check "script open again" "$(status $P)" "200"

docker rm -f $N >/dev/null
docker run -d --name $N --network none -e PYCGI_PASSWORD=x $I >/dev/null; sleep 3
check "editor and cron work offline" "$(docker exec $N python3 -c "
import urllib.request as u
o = u.build_opener(u.HTTPCookieProcessor())
o.open('http://localhost:8000/cgi-bin/login.py', b'password=x').read()
print(o.open('http://localhost:8000/cgi-bin/getcron.py').read().decode())")" "843275j"

[ $fails = 0 ] && echo "All checks passed"
exit $fails
