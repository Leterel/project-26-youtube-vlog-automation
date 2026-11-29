from pathlib import Path

from google.oauth2.credentials import Credentials
from google.auth.transport.requests import Request
from google.auth.exceptions import RefreshError
from google_auth_oauthlib.flow import InstalledAppFlow
from googleapiclient.discovery import build

SCOPES = [
    "https://www.googleapis.com/auth/youtube.upload",
    "https://www.googleapis.com/auth/youtube.readonly",
]

ROOT = Path(__file__).resolve().parent.parent
CLIENT_SECRET = ROOT / "config" / "client_secret.json"
TOKEN_FILE = ROOT / "config" / "token.json"

credentials = None

if TOKEN_FILE.exists():
    credentials = Credentials.from_authorized_user_file(
        str(TOKEN_FILE), SCOPES
    )

if credentials and credentials.expired and credentials.refresh_token:
    try:
        credentials.refresh(Request())
    except RefreshError:
        print("OAuth-Token ungueltig. Neue Anmeldung erforderlich.")
        credentials = None

if not credentials or not credentials.valid:
    flow = InstalledAppFlow.from_client_secrets_file(
        str(CLIENT_SECRET), SCOPES
    )
    credentials = flow.run_local_server(port=0)

youtube = build("youtube", "v3", credentials=credentials)

response = youtube.channels().list(
    part="snippet",
    mine=True
).execute()

if not response.get("items"):
    raise RuntimeError("Kein YouTube-Kanal gefunden. Token bleibt unveraendert.")

channel = response["items"][0]

backup_token = TOKEN_FILE.with_name("token.pre_reauth.json")
if TOKEN_FILE.exists() and not backup_token.exists():
    import shutil
    shutil.copy2(TOKEN_FILE, backup_token)

TOKEN_FILE.write_text(credentials.to_json(), encoding="utf-8")

print("\nOAuth erfolgreich.")
print("Kanalname:", channel["snippet"]["title"])
print("Kanal-ID:", channel["id"])
