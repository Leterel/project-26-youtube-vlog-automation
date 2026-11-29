# YouTube Vlog Automation

Local AI-powered YouTube vlog automation using Whisper (CUDA), Ollama, Python and the YouTube Data API v3.

## Purpose

This is a **personal, locally operated** project for processing the owner's vlog recordings, generating transcripts and suggested metadata, and uploading/scheduling videos on the owner's YouTube channel. This project is separate from [Project 15: YouTube Shorts Automation](https://github.com/Leterel/project-15-youtube-shorts-automation), which creates synthetic short-form videos.

## Public project information

The [project home page](https://leterel.github.io/project-26-youtube-vlog-automation/) and [privacy policy](https://leterel.github.io/project-26-youtube-vlog-automation/privacy.html) are maintained in `docs/` for GitHub Pages. These pages are optional documentation. GitHub Pages deployment and Google OAuth production verification are not required for the chosen workflow.

## Existing local implementation

The working local pipeline already exists independently of this repository. Its documented components include Python 3.12, Whisper Turbo with NVIDIA CUDA, Ollama Qwen3:8b and Google OAuth 2.0. The local workflow uses `INPUT`, `TRANSCRIPTS`, `METADATA`, `DONE` and `logs` directories.

The current local source code has **not been imported or audited for publication**. No claim is made that cloning this repository provides a runnable uploader yet.

## Security and publishing

Do not commit OAuth tokens, client secrets, channel state, unreviewed logs, original recordings, transcripts or generated metadata. The included `.gitignore` provides a baseline defense, not a substitute for reviewing every commit.

GitHub Pages is for public project documentation only. Google OAuth verification and YouTube API project auditing are independent processes; this website does not automatically grant either approval.


## Operational decision — 2026-11-29

Google Auth Platform remains **External / Testing**. The operator deliberately declines production publishing, branding completion, domain verification and app verification. The OAuth refresh token normally expires after seven days in this configuration. Reauthorize when expired, not for every video. Access tokens normally last about one hour and can be refreshed while the refresh token remains valid. Revocation or other failures can require earlier reauthorization.

## Local operation (Windows / PowerShell 7)

Working directory: `Y:\KONZEPTE\01 NICHT ARBEIT\VIDEOS\YOUTUBE\AB 2026-10-05`.

Run from the existing local project:

```powershell
Set-Location -LiteralPath 'Y:\KONZEPTE\01 NICHT ARBEIT\VIDEOS\YOUTUBE\AB 2026-10-05'
& 'C:\Users\User\AppData\Local\Programs\Python\Python312\python.exe' .\scripts\oauth_test.py
.\VORSCHAU.bat
# Only after successful preview:
.\START_MONITORED.ps1
```

If authorization is required, complete the browser flow with the intended YouTube account and confirm the returned channel. OAuth succeeded on 2026-11-29. No production verification is planned.

## Batch lifecycle and recovery

- INPUT contains source recordings and is not automatically emptied by the pipeline.
- TRANSCRIPTS and METADATA contain generated results; logs contain execution output.
- DONE is an existing project directory; the previous run explicitly reported that original recordings remain in INPUT.
- Preserve config/client_secret.json, config/token.json and config/pipeline_state.json locally.
- The pipeline uses SHA-256 and local/remote upload information for duplicate detection. Preserve state across batches.
- Before cleaning old generated results, confirm no pipeline is running and that INPUT contains only the intended new batch.
- The previous run ended with zero errors and a final scheduled publication of 2027-03-31 00:00 (+02:00). Actual future scheduling must be queried again; do not assume dates or upload success.
- On 2026-11-29 old generated results, logs and backups were removed locally. Active scripts, configuration and upload state were retained.
- Preview before starting monitored uploads. Inspect logs and YouTube Studio after completion.
- No local source files have been imported into this repository. Dependency versions and current runtime readiness must be checked locally.


## Preflight and direct upload — 2026-11-29

The local pipeline now calls a shared preflight before processing videos, regardless of which of the three launchers is used. It checks Python imports, FFmpeg availability, CUDA availability, Ollama API reachability, the configured qwen3:8b model and the presence of MP4 input. It displays input size, available project disk space and the seven-day OAuth testing reminder. If Ollama is unavailable, it attempts to start ollama serve in a separate Windows console and waits for the API. Existing OAuth and channel checks follow before video processing.

The change was installed locally and passed Python AST syntax validation. Runtime validation and automatic server startup testing remain pending. Disk space is informational, and model presence does not prove successful inference.

The previous preview was interrupted after two transcripts because Ollama was not running. No videos were uploaded by that preview. Ollama was subsequently started manually, its API returned HTTP 200, CUDA detected the RTX 3080 and qwen3:8b was listed. Existing nonempty transcripts are reused. The latest remote scheduled publication observed was 2027-04-05 00:00 Europe/Berlin.

A full preview is mandatory by operating policy; the current code does not yet enforce it. Direct monitored upload: `.\START_MONITORED.ps1`. The pipeline retains its duplicate checks and stops on upload errors. The new local pipeline backup is retained until runtime validation. Source code remains local and has not been published.


## Binding operating policy — 2026-11-29

1. Preview: check Ollama (ollama serve / ollama list), Qwen3:8b, FFmpeg, Whisper Turbo with NVIDIA CUDA, OAuth and INPUT. Generate TXT transcripts (not SRT), English titles and descriptions, exactly 15 distinct hashtags and proposed publication dates.
2. Review all generated metadata and dates before upload.
3. Monitored upload: reuse validated cached results. Current implementation still checks AI dependencies and can regenerate missing results; a strict upload-only gate is planned, not implemented.
4. Verify successful uploads, processing and publication dates in YouTube Studio.
5. Cleanup only after verification and explicit operator approval. Remove completed batch files and generated results only if no longer needed; preserve configuration, persistent upload state, active scripts and documentation. PowerShell Remove-Item bypasses the recycle bin; recycle-bin support on Y: is unverified. YouTube is not a lossless original-file backup.

No RUSH mode is planned. The new backup remains until runtime validation. The full startup checklist and strict phase separation are pending implementation. No automatic deletion is authorized.
