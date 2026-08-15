#!/usr/bin/env -S uv run --script
# /// script
# dependencies = [
#   "youtube_transcript_api"
# ]
# ///
from youtube_transcript_api import YouTubeTranscriptApi
import cgi
import cgitb
cgitb.enable()
form = cgi.FieldStorage()
video_id = form.getvalue("v")
print("Content-Type: text/plain\n")
print()
if video_id:
    ytt_api = YouTubeTranscriptApi()
    print(ytt_api.fetch(video_id))
else:
    print("Call this script with ?v=<video_id> to download the video transcript")