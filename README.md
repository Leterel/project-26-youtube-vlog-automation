# YouTube Vlog Automation

Local AI-powered YouTube vlog automation using Whisper (CUDA), Ollama, Python and the YouTube Data API v3.

## Purpose

This is a **personal, locally operated** project for processing the owner's vlog recordings, generating transcripts and suggested metadata, and uploading/scheduling videos on the owner's YouTube channel. This project is separate from [Project 15: YouTube Shorts Automation](https://github.com/Leterel/project-15-youtube-shorts-automation), which creates synthetic short-form videos.

## Public project information

The [project home page](https://leterel.github.io/project-26-youtube-vlog-automation/) and [privacy policy](https://leterel.github.io/project-26-youtube-vlog-automation/privacy.html) are maintained in `docs/` for GitHub Pages. **These links will work only after GitHub Pages is enabled** in Settings > Pages, using `main` and `/docs`.

## Existing local implementation

The working local pipeline already exists independently of this repository. Its documented components include Python 3.12, Whisper Turbo with NVIDIA CUDA, Ollama Qwen3:8b and Google OAuth 2.0. The local workflow uses `INPUT`, `TRANSCRIPTS`, `METADATA`, `DONE` and `logs` directories.

The current local source code has **not been imported or audited for publication**. No claim is made that cloning this repository provides a runnable uploader yet.

## Security and publishing

Do not commit OAuth tokens, client secrets, channel state, unreviewed logs, original recordings, transcripts or generated metadata. The included `.gitignore` provides a baseline defense, not a substitute for reviewing every commit.

GitHub Pages is for public project documentation only. Google OAuth verification and YouTube API project auditing are independent processes; this website does not automatically grant either approval.
