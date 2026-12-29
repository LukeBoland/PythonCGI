<img src="files/Editor/favicon.svg" width="96" alt="">

# PythonCGI

[![Build and test](https://github.com/LukeBoland/PythonCGI/actions/workflows/test.yml/badge.svg?branch=master)](https://github.com/LukeBoland/PythonCGI/actions/workflows/test.yml)
[![Docker pulls](https://img.shields.io/docker/pulls/bolandl/pythoncgi?logo=docker)](https://hub.docker.com/r/bolandl/pythoncgi)
[![Image size](https://img.shields.io/docker/image-size/bolandl/pythoncgi/latest?logo=docker)](https://hub.docker.com/r/bolandl/pythoncgi)
[![Last commit](https://img.shields.io/github/last-commit/LukeBoland/PythonCGI)](https://github.com/LukeBoland/PythonCGI/commits/master)
[![License: MIT](https://img.shields.io/github/license/LukeBoland/PythonCGI)](LICENSE)
![Python 3.13](https://img.shields.io/badge/python-3.13-3776AB?logo=python&logoColor=white)
![Debian 13](https://img.shields.io/badge/debian-13-A81D33?logo=debian)

A Docker image for writing, scheduling and running Python CGI scripts from the browser. Scripts run with [uv](https://docs.astral.sh/uv/), which installs the dependencies each script lists.

- **Script Editor:** create, edit, enable and disable scripts, and protect them with security codes.
- **Cron Editor:** schedule scripts or any other command.
- **Log Viewer** and **Health Check.**

The About page in the app explains how to write scripts and has examples.

## Run

```
docker build --pull --no-cache -t pythoncgi .
docker run -d --name pythoncgi --restart unless-stopped --log-opt max-size=10m -p 127.0.0.1:8000:8000 -e PYCGI_PASSWORD=change-me -v pythoncgi-scripts:/var/www/html/cgi-bin/scripts -v pythoncgi-data:/data pythoncgi
```

Open http://localhost:8000/ and log in. Without `PYCGI_PASSWORD`, a password is generated on the first start and shown in `docker logs pythoncgi`. To change the password, recreate the container with a new value.

`127.0.0.1:` keeps the server on this computer. To reach it from elsewhere, put an HTTPS proxy in front: passwords and security codes are otherwise sent unencrypted.

## Who can access what

| Address | Access |
| --- | --- |
| Management pages, `/cgi-bin/*.py`, `/logs/` | Login |
| `/cgi-bin/scripts/*` | Anyone, or only with the security code if the script has one |
| Other files you add to the web folder | Anyone |

Set a script's security code in the Script Editor. Only a hash is stored, so copy the code when you generate it. A lost code can be regenerated.

### Calling a script as a webhook

Send the code as a bearer token and the data in the request body. This runs `Example_1.py` with a form field:

```sh
curl -H "Authorization: Bearer CODE" \
     -d "name=Webhook" \
     http://localhost:8000/cgi-bin/scripts/Example_1.py
```

Many services send JSON instead:

```sh
curl -H "Authorization: Bearer CODE" \
     -H "Content-Type: application/json" \
     -d '{"name": "Webhook"}' \
     http://localhost:8000/cgi-bin/scripts/NAME.py
```

The `cgi` package does not parse JSON, so read the body in your script. Read exactly the number of bytes sent, or the script will wait for more:

```python
import json, os, sys
data = json.loads(sys.stdin.buffer.read(int(os.environ["CONTENT_LENGTH"])))
```

A missing or wrong code returns `401` and the script does not run. In PowerShell, put each command on one line without the backslashes.

Everything runs as the user `pycgi`, not root, except the cron daemon. Anyone who can log in can run any code as that user.

## Your data

Map a volume or folder to each of these. They hold everything that is kept when the container is recreated:

| Path | Contents |
| --- | --- |
| `/var/www/html/cgi-bin/scripts` | Your scripts |
| `/data/cron.tab` | Cron jobs, loaded when the container starts |
| `/data/logs/` | Logs, also available as `/var/www/html/logs`. Checked daily; those over 10 MB are rotated, keeping three old copies |
| `/data/password.json`, `/data/codes.json` | Password and security code hashes. Keep these private |

Other files you add to `/var/www/html` are lost when the container is recreated. If `/data` is not mapped, its contents go in a `.pycgi` folder on the scripts volume, which is never served.

If `cron.tab` has an error, no jobs are loaded. The container's log says so, and a copy is kept as `cron.tab.invalid`.

## Update

Run the build command again, then `docker rm -f pythoncgi` and the run command. `--pull --no-cache` is what brings in security updates.

Your existing scripts are never overwritten, but example scripts you deleted come back.

**From a version that mapped `/var/www/html`:** map the same volume to `/var/www/html/cgi-bin/scripts` instead, and a new one to `/data`. At the first start, your scripts stay, and your logs, cron jobs, password and security codes move to `/data`. Everything else moves to `/data/old-web/`, including other files you added to the web folder. Back up the volume first, as older versions cannot use it afterwards. The old mapping still works too.

**From a version without a login:** cron jobs were only stored inside the container. Before removing it, save them with `docker exec pythoncgi crontab -l`, then add them again in the Cron Editor. Also replace your copy of `Example_1.py`, which printed its input unescaped.

If the build stops at the `server.py` checksum, Debian has changed its version of that file. The Dockerfile explains what to do.

**From a version with Debian 12:** scripts now run on Python 3.13 instead of 3.11, and `curl`, `wget`, `tar`, `diff`, `nano`, Perl and `apt` are no longer included, because most of them brought in known vulnerabilities. Webserver cron jobs are converted automatically. Change your own scripts and custom cron commands if they call those programs. To run a script on the old version, add `# requires-python = "==3.11.*"` to its header.

The image has no package manager, so you cannot install Debian packages in it or in an image based on it. If your scripts need one, add it to the install list in the [Dockerfile](Dockerfile) and build your own image. Python packages are not affected: uv still downloads those.

## Internet access

Scripts with dependencies need it the first time they run. The management pages load jQuery and the code editor from public CDNs.

## Test

`bash test.sh` builds the image and checks it end to end. It takes about a minute, uses port 18765, and removes what it created. GitHub also runs it on every push to `master` and every pull request.

## License

[MIT](LICENSE), except [files/server.py](files/server.py). That is a modified copy of `http/server.py` from Python 3.13, Copyright (c) Python Software Foundation, under the [Python license](files/server.py.LICENSE.txt). The changes add logins, security codes and a private data folder, and change how CGI scripts are started and how their output and status are sent.

The Docker image also contains Debian packages and uv, which have their own licenses.
