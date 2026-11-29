#!/usr/bin/env python3
"""Local Whisper/Ollama -> YouTube scheduled uploads. Python 3.12."""
import argparse
import hashlib
import json
import os
import re
import subprocess
import sys
import time
import urllib.request
from datetime import datetime, timedelta, timezone
from pathlib import Path
from zoneinfo import ZoneInfo

from google.oauth2.credentials import Credentials
from google.auth.transport.requests import Request
from googleapiclient.discovery import build
from googleapiclient.errors import HttpError
from googleapiclient.http import MediaFileUpload

ROOT = Path(__file__).resolve().parent.parent
INPUT = ROOT / 'INPUT'
TRANSCRIPTS = ROOT / 'TRANSCRIPTS'
METADATA = ROOT / 'METADATA'
DONE = ROOT / 'DONE'
CONFIG = ROOT / 'config'
LOGS = ROOT / 'logs'
STATE_PATH = CONFIG / 'pipeline_state.json'
BERLIN = ZoneInfo('Europe/Berlin')
MODEL = 'qwen3:8b'
MARKER = 'YT-AUTO-SOURCE-SHA256:'


def save_json(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_name(path.name + '.tmp')
    tmp.write_text(json.dumps(value, ensure_ascii=False, indent=2), encoding='utf-8')
    os.replace(tmp, path)


def load_json(path, default):
    return json.loads(path.read_text(encoding='utf-8')) if path.exists() else default


def sha256(path, report=None):
    h = hashlib.sha256()
    processed = 0
    last_report = 0.0
    with path.open('rb') as f:
        for chunk in iter(lambda: f.read(4 * 1024 * 1024), b''):
            h.update(chunk)
            processed += len(chunk)
            now = time.monotonic()
            if report and now - last_report >= 1:
                report(processed)
                last_report = now
    if report:
        report(processed)
    return h.hexdigest()


def api():
    path = CONFIG / 'token.json'
    if not path.exists():
        raise RuntimeError('config/token.json fehlt. OAuth zuerst ausführen.')
    creds = Credentials.from_authorized_user_file(str(path))
    if creds.expired and creds.refresh_token:
        creds.refresh(Request())
        save_json(path, json.loads(creds.to_json()))
    if not creds.valid:
        raise RuntimeError('YouTube OAuth ungültig. Erneut anmelden.')
    return build('youtube', 'v3', credentials=creds, cache_discovery=False)


def channel_videos(youtube):
    channels = youtube.channels().list(part='contentDetails', mine=True).execute().get('items', [])
    if not channels:
        raise RuntimeError('Kein YouTube-Kanal für OAuth-Zugang gefunden.')
    playlist = channels[0]['contentDetails']['relatedPlaylists']['uploads']
    ids, page = [], None
    while True:
        response = youtube.playlistItems().list(part='contentDetails', playlistId=playlist, maxResults=50, pageToken=page).execute()
        ids.extend(x['contentDetails']['videoId'] for x in response.get('items', []))
        page = response.get('nextPageToken')
        if not page:
            break
    result = []
    for i in range(0, len(ids), 50):
        result.extend(youtube.videos().list(part='status,snippet', id=','.join(ids[i:i+50])).execute().get('items', []))
    return result


def latest_slot(videos):
    now = datetime.now(timezone.utc)
    scheduled = []
    for video in videos:
        status = video.get('status', {})
        value = status.get('publishAt')
        if value and status.get('privacyStatus') == 'private':
            dt = datetime.fromisoformat(value.replace('Z', '+00:00'))
            if dt > now:
                scheduled.append(dt.astimezone(BERLIN))
    if not scheduled:
        raise RuntimeError('Keine zukünftigen geplanten Videos gefunden. Sicherheitsstopp statt willkürlicher Terminwahl.')
    return max(scheduled)


def next_slot(last):
    # Advance local calendar day; retain local clock time across DST changes.
    d = last.astimezone(BERLIN).date() + timedelta(days=1)
    local = datetime(d.year, d.month, d.day, last.hour, last.minute, last.second, tzinfo=BERLIN)
    if local.astimezone(timezone.utc) <= datetime.now(timezone.utc):
        raise RuntimeError('Nächster Termin liegt in der Vergangenheit.')
    return local


def transcript(video, digest):
    path = TRANSCRIPTS / (video.stem + '.txt')
    stamp = path.with_suffix('.sha256')
    if path.exists() and path.stat().st_size > 0 and stamp.exists() and stamp.read_text().strip() == digest:
        return path.read_text(encoding='utf-8-sig', errors='replace')
    print('  Whisper Turbo CUDA ...', flush=True)
    command = [sys.executable, '-m', 'whisper', str(video), '--model', 'turbo', '--device', 'cuda', '--output_format', 'txt', '--output_dir', str(TRANSCRIPTS)]
    subprocess.run(command, check=True, cwd=str(ROOT), stderr=subprocess.STDOUT)
    if not path.exists() or not path.stat().st_size:
        raise RuntimeError('Whisper hat kein gültiges Transkript erzeugt.')
    stamp.write_text(digest, encoding='ascii')
    return path.read_text(encoding='utf-8-sig', errors='replace')


def metadata(video, text, digest):
    path = METADATA / (video.stem + '.json')
    if path.exists():
        obj = load_json(path, {})
        if obj.get('source_sha256') == digest and valid_metadata(obj):
            return obj
    # Avoid silently truncating: user should know that long transcripts exceed context.
    if len(text) > 12000:
        print('  Hinweis: langes Transkript, Ausschnitte aus Anfang/Mitte/Ende für Metadaten.')
        part = 3900
        middle = len(text)//2
        text = text[:part] + '\n[... MIDDLE ...]\n' + text[middle-part//2:middle+part//2] + '\n[... END ...]\n' + text[-part:]
    prompt = ("Write metadata in ENGLISH for a personal YouTube vlog based ONLY on the transcript. "
              "Return a JSON object with keys title, description, hashtags. "
              "Title: accurate, appealing, under 100 characters. "
              "Description: natural, concise, no invented facts or unsupported claims. "
              "Hashtags: exactly 15 DISTINCT strings starting with #, no spaces. "
              "Do not claim high-quality recording or events absent from the transcript. "
              "No preamble. Transcript:\n" + text)
    for attempt in range(3):
        payload = json.dumps({'model': MODEL, 'prompt': prompt, 'stream': False,
                              'format': 'json', 'think': False,
                              'options': {'temperature': 0.2, 'num_ctx': 8192}}).encode('utf-8')
        req = urllib.request.Request('http://127.0.0.1:11434/api/generate', data=payload,
                                     headers={'Content-Type': 'application/json'})
        with urllib.request.urlopen(req, timeout=600) as r:
            obj = json.loads(json.load(r)['response'])
        if valid_metadata(obj):
            obj['source_sha256'] = digest
            obj['source_filename'] = video.name
            save_json(path, obj)
            (METADATA / (video.stem + '.txt')).write_text(
                obj['title'] + '\n\n' + obj['description'] + '\n\n' + ' '.join(obj['hashtags']) + '\n', encoding='utf-8')
            return obj
        prompt += '\nIMPORTANT: Previous response invalid. Exactly 15 distinct #hashtags, valid JSON, title <100 chars.'
    raise RuntimeError('Qwen lieferte nach 3 Versuchen keine gültigen Metadaten.')


def valid_metadata(obj):
    if not isinstance(obj, dict):
        return False
    title, desc, tags = obj.get('title'), obj.get('description'), obj.get('hashtags')
    return (isinstance(title, str) and 1 <= len(title.strip()) <= 99
            and isinstance(desc, str) and len(desc.strip()) >= 40
            and isinstance(tags, list) and len(tags) == 15
            and all(isinstance(t, str) and re.fullmatch(r'#[A-Za-z0-9_]+', t) for t in tags)
            and len({t.lower() for t in tags}) == 15)


def upload(youtube, video, meta, digest, slot):
    # Marker supports recovery if process crashes after upload but before local state is saved.
    description = (meta['description'].strip() + '\n\n' + ' '.join(meta['hashtags'])
                   + '\n\nSource file: ' + video.name + '\n' + MARKER + digest)
    if len(description) > 5000:
        raise RuntimeError('YouTube-Beschreibung zu lang.')
    body = {'snippet': {'title': meta['title'].strip(), 'description': description,
                        'categoryId': '22'},
            'status': {'privacyStatus': 'private',
                       'publishAt': slot.astimezone(timezone.utc).isoformat().replace('+00:00', 'Z'),
                       'selfDeclaredMadeForKids': False}}
    media = MediaFileUpload(str(video), chunksize=8 * 1024 * 1024, resumable=True)
    request = youtube.videos().insert(part='snippet,status', body=body, media_body=media)
    import ssl
    import time

    response = None
    retries = 0
    started = time.monotonic()
    while response is None:
        try:
            status, response = request.next_chunk()
            sent = video.stat().st_size if response is not None else (status.resumable_progress if status else 0)
            elapsed = max(time.monotonic() - started, 0.001)
            print(f'  PROGRESS {sent} {video.stat().st_size} {sent * 8 / elapsed / 1e6:.2f} Mbps', flush=True)
            retries = 0
        except (ssl.SSLError, ConnectionError, TimeoutError, OSError) as exc:
            retries += 1
            if retries > 5:
                raise
            wait = min(2 ** retries, 30)
            print(f'  Verbindungsfehler: {exc}. Versuch {retries}/5, warte {wait}s ...', flush=True)
            time.sleep(wait)
    video_id = response.get('id')
    if not video_id:
        raise RuntimeError('YouTube gab keine Video-ID zurück. Kanal prüfen, bevor erneut versucht wird.')
    return video_id


def preflight(upload_mode=False):
    if upload_mode:
        print("[UPLOAD] Nur freigegebene Vorschau-Daten; keine KI.", flush=True)
        return
    print("ACHTUNG: ollama serve / ollama list / Qwen3:8b / Whisper Turbo CUDA / TXT / English title + description + 15 hashtags", flush=True)
    import shutil
    import torch
    import whisper

    print('\n========================================', flush=True)
    print(' YOUTUBE VLOG AUTOMATION - PREFLIGHT', flush=True)
    print('========================================', flush=True)

    print(f'[OK] Python {sys.version.split()[0]}')

    if not shutil.which('ffmpeg'):
        raise RuntimeError('FFmpeg nicht gefunden.')
    print('[OK] FFmpeg')

    if not torch.cuda.is_available():
        raise RuntimeError('CUDA nicht verfuegbar.')
    print(f'[OK] CUDA: {torch.cuda.get_device_name(0)}')
    print('[OK] Whisper')

    def ollama_models():
        with urllib.request.urlopen(
            'http://127.0.0.1:11434/api/tags', timeout=5
        ) as response:
            return json.load(response).get('models', [])

    try:
        models = ollama_models()
    except OSError:
        print('[INFO] Ollama nicht erreichbar. Server manuell starten.', flush=True)

        executable = shutil.which('ollama')
        if not executable:
            raise RuntimeError('Ollama nicht gefunden.')

        raise RuntimeError(
            'Ollama nicht erreichbar. Im ersten Windows-Terminal-Tab '
            'ollama serve starten und Vorschau erneut ausfuehren.'
        )

    print('[OK] Ollama API')

    if MODEL not in {model.get('name') for model in models}:
        raise RuntimeError(f'Ollama-Modell fehlt: {MODEL}')

    print(f'[OK] Modell: {MODEL}')

    if not INPUT.is_dir():
        raise RuntimeError('INPUT-Verzeichnis fehlt.')

    files = [
        p for p in INPUT.iterdir()
        if p.is_file() and p.suffix.lower() == '.mp4'
    ]

    if not files:
        raise RuntimeError('Keine MP4-Dateien in INPUT.')

    total = sum(p.stat().st_size for p in files)
    free = shutil.disk_usage(ROOT).free

    print(f'[OK] INPUT: {len(files)} MP4 / {total / 1024**3:.2f} GiB')
    print(f'[INFO] Freier Projektspeicher: {free / 1024**3:.2f} GiB')

    print('[HINWEIS] Google OAuth: External / Testing')
    print('[HINWEIS] Refresh Token laeuft nach 7 Tagen ab.')
    print('[HINWEIS] Bei OAuth-Fehler scripts/oauth_test.py ausfuehren.')
    print('========================================\n', flush=True)



def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--upload', action='store_true', help='ECHTE Uploads und Veröffentlichungstermine aktivieren')
    args = parser.parse_args()
    manifest_path = CONFIG / 'preview_manifest.json'
    if not args.upload:
        manifest_path.unlink(missing_ok=True)
    preflight(args.upload)
    for folder in (INPUT, TRANSCRIPTS, METADATA, DONE, LOGS):
        folder.mkdir(parents=True, exist_ok=True)
    state = load_json(STATE_PATH, {})
    youtube = api()
    print('YouTube-Kanal und bestehende Videos werden gelesen ...', flush=True)
    remote = channel_videos(youtube)
    last = latest_slot(remote)
    print(f'Letzter geplanter Termin: {last.isoformat()}')
    remote_hashes = {}
    for v in remote:
        match = re.search(re.escape(MARKER) + r'([0-9a-f]{64})', v.get('snippet', {}).get('description', ''))
        if match:
            remote_hashes[match.group(1)] = v['id']
    files = sorted((v for v in INPUT.iterdir() if v.is_file() and v.suffix.lower() == '.mp4'), key=lambda v: v.name.lower())
    print(f'INPUT: {len(files)} MP4 | Modus: {"UPLOAD" if args.upload else "VORSCHAU (kein Upload)"}')
    if not files:
        raise RuntimeError('Keine MP4-Dateien in INPUT.')
    fingerprints = {}
    batch_bytes = sum(v.stat().st_size for v in files)
    batch_read = 0
    print(f'BATCH_BYTES {batch_bytes}', flush=True)

    for index, video in enumerate(files, 1):
        file_size = video.stat().st_size
        print(f'HASH_FILE {index} {len(files)} {video.name}', flush=True)

        def report_hash(processed):
            print(f'HASH_PROGRESS {batch_read + processed} {batch_bytes}', flush=True)

        fingerprints[video.name] = sha256(video, report_hash)
        batch_read += file_size

    print('HASH_DONE', flush=True)
    prepared = {}
    if args.upload:
        manifest = load_json(manifest_path, {})
        if manifest.get('files') != fingerprints:
            raise RuntimeError('Vollstaendige aktuelle Vorschau erforderlich.')
        prepared = manifest.get('prepared', {})
        for video in files:
            digest = fingerprints[video.name]
            if digest in remote_hashes or state.get(digest, {}).get('video_id'):
                continue
            entry = prepared.get(video.name, {})
            path = METADATA / (video.stem + '.json')
            meta = load_json(path, {})
            if not valid_metadata(meta) or meta.get('source_sha256') != digest or entry.get('metadata_sha256') != sha256(path):
                raise RuntimeError(f'Vorschau fehlt oder Metadaten geaendert: {video.name}')
        print('Vorschau kontrolliert? UPLOAD eingeben:', flush=True)
        if input().strip() != 'UPLOAD':
            return 1
    failures = 0
    for video in files:
        try:
            print(f'\n{video.name}', flush=True)
            digest = fingerprints[video.name]
            if sha256(video) != digest:
                raise RuntimeError("Quelldatei seit Batch-Pruefung geaendert.")
            old = state.get(digest, {})
            if digest in remote_hashes:
                print('  Bereits auf YouTube vorhanden:', remote_hashes[digest])
                state[digest] = {'filename': video.name, 'video_id': remote_hashes[digest], 'status': 'uploaded'}
                save_json(STATE_PATH, state)
                continue
            if old.get('video_id'):
                print('  Laut lokalem Status bereits hochgeladen:', old['video_id'])
                continue
            if args.upload:
                path = METADATA / (video.stem + '.json')
                if sha256(path) != prepared[video.name]['metadata_sha256']:
                    raise RuntimeError('Metadaten nach Freigabe geaendert.')
                meta = load_json(path, {})
            else:
                content = transcript(video, digest)
                meta = metadata(video, content, digest)
            slot = next_slot(last)
            print('  Titel:', meta['title'])
            print('  Geplant:', slot.isoformat())
            if not args.upload:
                prepared[video.name] = {'metadata_sha256': sha256(METADATA / (video.stem + '.json')), 'publish_at': slot.isoformat()}
                print('  PREVIEW OK', flush=True)
                last = slot
                continue
            # Preflight recheck immediately before upload (also protects against reruns).
            refreshed = channel_videos(youtube)
            duplicate = next((v['id'] for v in refreshed if MARKER + digest in v.get('snippet', {}).get('description', '')), None)
            if duplicate:
                state[digest] = {'filename': video.name, 'video_id': duplicate, 'status': 'uploaded'}
                save_json(STATE_PATH, state)
                print('  Schon hochgeladen:', duplicate)
                continue
            latest_remote = latest_slot(refreshed)
            if latest_remote > last:
                last = latest_remote
                slot = next_slot(last)
                print('  Termin aktualisiert:', slot.isoformat())
            video_id = upload(youtube, video, meta, digest, slot)
            state[digest] = {'filename': video.name, 'video_id': video_id,
                             'publish_at': slot.isoformat(), 'status': 'scheduled'}
            save_json(STATE_PATH, state)
            last = slot
            print('  OK: https://www.youtube.com/watch?v=' + video_id)
            # No automatic deletion/move: originals stay untouched.
        except (Exception, KeyboardInterrupt) as exc:
            failures += 1
            print(f'  FEHLER: {type(exc).__name__}: {exc}', file=sys.stderr)
            if isinstance(exc, KeyboardInterrupt):
                raise
            # Stop on upload uncertainty to prevent duplicates or schedule collisions.
            if args.upload:
                print('  Sicherheitsstopp: Fehler prüfen, dann erneut starten.', file=sys.stderr)
                break
    if not args.upload and not failures:
        save_json(manifest_path, {'files': fingerprints, 'prepared': prepared})
    print(f'\nFertig. Fehler: {failures}. Originalvideos bleiben in INPUT.')
    return 1 if failures else 0


if __name__ == '__main__':
    sys.stdout.reconfigure(encoding='utf-8', errors='replace')
    sys.stderr = sys.stdout
    os.environ['PYTHONUTF8'] = '1'
    os.environ['PYTHONIOENCODING'] = 'utf-8'
    import msvcrt
    CONFIG.mkdir(parents=True, exist_ok=True)
    with (CONFIG / 'pipeline.lock').open('a+b') as lock:
        lock.seek(0)
        try:
            msvcrt.locking(lock.fileno(), msvcrt.LK_NBLCK, 1)
        except OSError:
            sys.exit('Pipeline bereits aktiv.')
        try:
            sys.exit(main())
        finally:
            lock.seek(0)
            msvcrt.locking(lock.fileno(), msvcrt.LK_UNLCK, 1)
