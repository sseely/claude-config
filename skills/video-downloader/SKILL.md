---
name: video-downloader
description: Download YouTube videos with customizable quality and format options. Use this skill when the user asks to download, save, or grab YouTube videos. Supports various quality settings (best, 1080p, 720p, 480p, 360p), multiple formats (mp4, webm, mkv), and audio-only downloads as MP3. Not for downloading from sites other than YouTube, or for general-purpose media conversion.
---

# video-downloader

## Quick Start

Before downloading, tell the user the URL, the destination (`~/Downloads/`),
and the size (`filesize_approx` from `yt-dlp --dump-json --no-playlist URL`,
else "unknown"), and wait for a yes. If yt-dlp is missing, ask before passing
`--install-yt-dlp`; without that flag the script exits 1 with an install hint.

The simplest way to download a video once confirmed:

```bash
python3 "${CLAUDE_SKILL_DIR}/scripts/download_video.py" "https://www.youtube.com/watch?v=VIDEO_ID"
```

This downloads the video in best available quality as MP4 to `~/Downloads/`.

**Note:** Playlists are skipped by default — pass a single video URL.

## Options

### Quality Settings

Use `-q` or `--quality` to specify video quality:

- `best` (default): Highest quality available
- `1080p`: Full HD
- `720p`: HD
- `480p`: Standard definition
- `360p`: Lower quality
- `worst`: Lowest quality available

Example:
```bash
python3 "${CLAUDE_SKILL_DIR}/scripts/download_video.py" "URL" -q 720p
```

### Format Options

Use `-f` or `--format` to specify output format (video downloads only):

- `mp4` (default): Most compatible
- `webm`: Modern format
- `mkv`: Matroska container

Example:
```bash
python3 "${CLAUDE_SKILL_DIR}/scripts/download_video.py" "URL" -f webm
```

### Audio Only

Use `-a` or `--audio-only` to download only audio as MP3:

```bash
python3 "${CLAUDE_SKILL_DIR}/scripts/download_video.py" "URL" -a
```

### Custom Output Directory

Use `-o` or `--output` to specify a different output directory:

```bash
python3 "${CLAUDE_SKILL_DIR}/scripts/download_video.py" "URL" -o /path/to/directory
```

## Complete Examples

1. Download video in 1080p as MP4:
```bash
python3 "${CLAUDE_SKILL_DIR}/scripts/download_video.py" "https://www.youtube.com/watch?v=dQw4w9WgXcQ" -q 1080p
```

2. Download audio only as MP3:
```bash
python3 "${CLAUDE_SKILL_DIR}/scripts/download_video.py" "https://www.youtube.com/watch?v=dQw4w9WgXcQ" -a
```

3. Download in 720p as WebM to custom directory:
```bash
python3 "${CLAUDE_SKILL_DIR}/scripts/download_video.py" "https://www.youtube.com/watch?v=dQw4w9WgXcQ" -q 720p -f webm -o /custom/path
```

## Important Notes

- Downloads are saved to `~/Downloads/` by default
- Video filename is automatically generated from the video title
- The script installs yt-dlp only when you pass `--install-yt-dlp`, after the user agrees
<!-- Code review (2026-09-02): no failure path for private, age-restricted, or geo-blocked videos. Revisit on the first silent download failure. -->
- Higher quality videos may take longer to download and use more disk space
