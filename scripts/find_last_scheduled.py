from pathlib import Path
from datetime import datetime, timedelta
from zoneinfo import ZoneInfo

from google.oauth2.credentials import Credentials
from google.auth.transport.requests import Request
from googleapiclient.discovery import build

SCOPES = [
    "https://www.googleapis.com/auth/youtube.upload",
    "https://www.googleapis.com/auth/youtube.readonly",
]

TOKEN_FILE = Path(__file__).resolve().parent.parent / "config" / "token.json"

credentials = Credentials.from_authorized_user_file(
    TOKEN_FILE,
    SCOPES
)

if credentials.expired and credentials.refresh_token:
    credentials.refresh(Request())
    TOKEN_FILE.write_text(
        credentials.to_json(),
        encoding="utf-8"
    )

youtube = build("youtube", "v3", credentials=credentials)

print("Suche geplante Videos auf YouTube...")

# Eigene Upload-Playlist ermitteln
channel_response = youtube.channels().list(
    part="contentDetails",
    mine=True
).execute()

uploads_playlist = (
    channel_response["items"][0]
    ["contentDetails"]
    ["relatedPlaylists"]
    ["uploads"]
)

# Alle Video-IDs aus der Upload-Playlist holen
video_ids = []
page_token = None

while True:
    response = youtube.playlistItems().list(
        part="contentDetails",
        playlistId=uploads_playlist,
        maxResults=50,
        pageToken=page_token
    ).execute()

    video_ids.extend(
        item["contentDetails"]["videoId"]
        for item in response["items"]
    )

    page_token = response.get("nextPageToken")

    if not page_token:
        break

# Status der Videos in Paketen von maximal 50 abrufen
scheduled_dates = []

for i in range(0, len(video_ids), 50):
    batch = video_ids[i:i + 50]

    response = youtube.videos().list(
        part="status",
        id=",".join(batch)
    ).execute()

    for video in response["items"]:
        publish_at = video["status"].get("publishAt")

        if publish_at:
            dt = datetime.fromisoformat(
                publish_at.replace("Z", "+00:00")
            )
            scheduled_dates.append(dt)

if not scheduled_dates:
    print("Keine geplanten Videos gefunden.")
else:
    last_scheduled = max(scheduled_dates)

    berlin = ZoneInfo("Europe/Berlin")

    last_local = last_scheduled.astimezone(berlin)
    next_local = last_local + timedelta(days=1)

    print()
    print(f"Geplante Videos gefunden: {len(scheduled_dates)}")
    print(
        f"Letztes geplantes Video: "
        f"{last_local:%d.%m.%Y %H:%M} Uhr"
    )
    print(
        f"Nächster freier Termin:  "
        f"{next_local:%d.%m.%Y %H:%M} Uhr"
    )
