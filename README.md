# Chaturdown

Monitors multiple Chaturbate rooms simultaneously and automatically records any that go live. Designed for always-on use on servers, NAS, SBCs (Raspberry Pi, etc.), or any machine that runs in the background. A real-time curses TUI shows Online/Offline status, recording duration, and live file size per room.

![Python](https://img.shields.io/badge/python-3.10%2B-blue)
![License](https://img.shields.io/badge/license-MIT-green)
![Platform](https://img.shields.io/badge/platform-Linux%20%7C%20macOS%20%7C%20Windows-lightgrey)

## Linux/MacOs:

<img width="1887" height="918" alt="Linux_TUI" src="https://github.com/user-attachments/assets/1d815fb1-b201-4f26-958c-b77f83ba1bcc" />

## Windows:

<img width="1908" height="914" alt="Windows_TUI" src="https://github.com/user-attachments/assets/38617f78-98e0-4380-aa24-4a7e530869a8" />



---

> [!NOTE]
> **December 2026: Chaturbate briefly blocked yt-dlp/ffmpeg.** From December 11 to 16, 2026, Chaturbate's video servers refused (`403 Forbidden`) any connection that didn't look like a real web browser. Chaturbate has since reverted that, and recording with yt-dlp works again, **Windows included** ([yt-dlp#18231](https://github.com/yt-dlp/yt-dlp/issues/18231)). On **Linux and macOS**, Chaturdown still records through its built-in native fetcher (`native_fetch.py`), which impersonates a browser, in case the block comes back. Run setup again to install its dependency (`curl_cffi`). If recordings start failing with 403 again, see [Recording fails with 403 Forbidden](#recording-fails-with-403-forbidden) below.

---

## Features

- Polls multiple rooms in parallel via the Chaturbate public API
- Usernames live in `models.txt` and are re-checked automatically — add or remove rooms without restarting
- Sends a matching User-Agent (required to pass Chaturbate/Cloudflare's bot checks), with optional proxy support
- Spawns a separate download thread per room — multiple streams record simultaneously
- Built-in native fetcher (Linux/macOS) that downloads the stream itself while impersonating a real browser, so it keeps working if Chaturbate's video servers block non-browser connections again. ffmpeg only writes the file
- Real-time TUI: Online/Offline status, recording duration, and live file size
- Dashboard auto-arranges into multiple side-by-side columns on a wide enough terminal instead of one tall list that runs out of room — scales much better to watching hundreds of rooms at once, and says so if any still don't fit
- Stall detection: gracefully stops a hung yt-dlp process (SIGINT on Linux/macOS, Ctrl+Break on Windows)
- Sequential per-room file numbering (`username_001.mkv`, `username_002.mkv`, …) or the naming can be manually set
- Download log with automatic 2-day pruning
- Automatic yt-dlp self-update (configurable interval)
- Checks GitHub for new Chaturdown releases on startup and lets you know — one prompt to permanently silence it if you don't want it
- Debugging messages

---

## Requirements

- Python 3.10+ (on Windows: 3.10 to 3.14 — see below) **or** [uv](https://docs.astral.sh/uv/). If you have neither, the setup script offers to install uv for you, and uv downloads its own private copy of Python just for Chaturdown
- `ffmpeg`. The setup script offers to install it for you if it's missing
- All Python dependencies are installed into the venv automatically by the setup script for your OS
- **Runs natively on Linux, macOS, and Windows** — no WSL needed. On Windows, `curses` is provided by the `windows-curses` package (installed automatically by `setup_windows.bat`), and `Chaturdown.py` can be launched by double-clicking it once setup has run.

---

## Installation

The setup script does almost everything for you. It always asks before installing anything on your system.

### Windows

1. **Download this project** (green "Code" button → "Download ZIP" if you're not using git) and unzip it somewhere, or:
   ```
   git clone https://github.com/reveler-hub/chaturdown.git
   cd chaturdown
   ```

2. **Run `setup_windows.bat`** — double-click it, or run it from a terminal in that folder. It will:
   - Use uv if you have it (with its own Python 3.13), otherwise your installed Python if it's version 3.10 to 3.14. If you have neither, or your Python is too new, it offers to install uv (`winget install astral-sh.uv`), so you don't need to install Python yourself. Your own Python is never changed
   - Create the `Chaturdown_Venv\` virtual environment and install all Python dependencies (`requests`, `yt-dlp`, `windows-curses`) into it
   - Offer to install ffmpeg (`winget install ffmpeg`) if it's missing
   - Ask for your browser's User-Agent (see [Add cookies and set your User-Agent](#add-cookies-and-set-your-user-agent))

   > Prefer installing Python yourself? Get **Python 3.14 or older** from [python.org/downloads/windows](https://www.python.org/downloads/windows/), regular 64-bit — not the newest release, and not the ARM64 or "free-threaded" builds. `windows-curses`, which draws Chaturdown's screen on Windows, doesn't support those yet. If setup finds one of them, it leaves it alone and offers uv instead. Tick **"Add python.exe to PATH"** on the first screen of the installer.

3. Export your cookies — see [Add cookies and set your User-Agent](#add-cookies-and-set-your-user-agent) below.

### macOS / Linux

1. **Clone the repository**

   ```bash
   git clone https://github.com/reveler-hub/chaturdown.git
   cd chaturdown
   ```

2. **Run setup**

   ```bash
   ./setup.sh
   ```

   `setup.sh` will:
   - Use uv if you have it, otherwise your system's Python 3.10+. If neither works (for example Debian/Ubuntu without `python3-venv`), it offers to install uv for you
   - Create the `Chaturdown_Venv/` virtual environment and install all Python dependencies (`requests`, `yt-dlp`, `curl_cffi`) into it
   - Offer to install ffmpeg with your package manager (`apt`, `dnf`, `pacman` or `brew`) if it's missing. On Linux this asks for your password
   - Ask for your browser's User-Agent (see [Add cookies and set your User-Agent](#add-cookies-and-set-your-user-agent))

   > Prefer installing things yourself first? `sudo apt install python3 python3-venv ffmpeg` (Ubuntu/Debian), `sudo pacman -S python ffmpeg` (Arch), `sudo dnf install python3 ffmpeg` (Fedora) or `brew install python ffmpeg` (macOS).

   #### Fix missing emoji (tofu squares □□□)

   If the TUI shows blank boxes instead of emoji, install Nerd Font emoji support:

   ```bash
   sudo apt install fonts-noto-color-emoji
   fc-cache -fv
   ```

   Then restart your terminal.

3. Export your cookies — see [Add cookies and set your User-Agent](#add-cookies-and-set-your-user-agent) below.

### Add cookies and set your User-Agent

Chaturdown requires a Netscape-format cookies file to authenticate with Chaturbate, **and** a matching User-Agent — both are required, not optional. Chaturbate's Cloudflare protection ties your session to the specific browser that exported the cookies, and will block every request with a `403 Forbidden` error if the User-Agent doesn't match, even with valid, freshly-exported cookies.

**User-Agent:** the setup script asks for it and saves it in `Chaturdown_Settings.txt`. To get it, open **[whatsmyua.info](https://whatsmyua.info/)** in the browser you'll export cookies from and copy the string at the top (it starts with `Mozilla/5.0`). You can also Google **"what is my user agent"**. To change it later, run setup again. (Setting `USER_AGENT` near the top of `Chaturdown.py` still works too, but `Chaturdown_Settings.txt` takes priority if it exists.)

**Cookies:** this is the one step that can't be automated, because only your own browser can export them.

1. Install a browser extension such as [Get cookies.txt LOCALLY](https://chromewebstore.google.com/detail/get-cookiestxt-locally/cclelndahbckbenkjhflpdbgdldlbecc) (Chrome) or
https://addons.mozilla.org/en-US/firefox/addon/get-cookies-txt-locally/ (Firefox)
2. Navigate to `chaturbate.com` while logged in
3. Use the extension to export cookies for the current site
4. Save the file as `Chaturdown_Cookies.txt` in the same folder as `Chaturdown.py`

**Important:** match the browser that *exported the cookies*, not the machine `Chaturdown.py` happens to be running on. If you exported cookies from Chrome on your everyday desktop but run Chaturdown somewhere else (a VM, a headless server, etc.), the User-Agent should still describe that original Chrome — not the OS actually running the script.

**Browser impersonation (`IMPERSONATE`, Linux/macOS):** separate from the User-Agent above. When the native fetcher downloads the video, it makes its connection look like a real browser, because Chaturbate's video servers have blocked anything else before. It's set to `firefox` by default and **doesn't need to match the browser you exported cookies from** — the video servers never see your cookies. You only need to change it if recordings start failing with `403 Forbidden` again. To change it, add a line to `Chaturdown_Settings.txt`:

```
IMPERSONATE = chrome
```

Choices include `firefox`, `chrome`, `safari` and `edge`. (Setting `IMPERSONATE` near the top of `Chaturdown.py` also works, but `Chaturdown_Settings.txt` takes priority.)

If Cloudflare ever starts blocking requests later, export a fresh cookies file from that same browser and replace `Chaturdown_Cookies.txt` — no restart needed, Chaturdown picks it up on the next poll cycle. If it's still blocked with fresh cookies and a correctly matching User-Agent, see [Proxy](https://github.com/reveler-hub/Chaturdown/wiki/Proxy) on the wiki — you may also need one.

### Add your models

Create a `models.txt` file in the same folder as `Chaturdown.py`, one username per line:

```
model_username_1
model_username_2
```

Blank lines and lines starting with `#` are ignored. This file is checked automatically for changes — add or remove usernames anytime and Chaturdown picks them up without a restart. See [Live Model List](#live-model-list) below for details, including how to change the check frequency.

### Configure

Open `Chaturdown.py` and edit the configuration block near the top if you want to change any defaults:

```python
VIDEOS_DIR_STR                  = "./Videos"
DOWNLOAD_LOG_STR                = "./Chaturdown_logs.txt"
YTDLP_UPDATE_INTERVAL           = 86400  # seconds between yt-dlp self-updates (0 = disabled)
DEFAULT_MODELS_RELOAD_INTERVAL  = 120    # used if models.txt doesn't set its own interval=

POLL_MIN      = 60    # minimum seconds between live checks
POLL_MAX      = 120   # maximum seconds between live checks
STALL_TIMEOUT = 180   # seconds of yt-dlp silence before declaring a stall
```

(yt-dlp itself doesn't need configuring — Chaturdown finds it automatically: the copy installed into `Chaturdown_Venv` by setup, or a global install on PATH otherwise.)

Everything above is all most people ever need to touch. There's a further set of optional, power-user settings — see [Advanced Mode](https://github.com/reveler-hub/Chaturdown/wiki/Advanced-Mode) on the wiki.

---

## Usage

```bash
./Chaturdown.py
```

On Windows, just double-click `Chaturdown.py` instead (it automatically relaunches itself under `Chaturdown_Venv`'s own Python).

The TUI launches immediately:

<img width="786" height="441" alt="TUI_small" src="https://github.com/user-attachments/assets/c49b57e6-89e9-4ded-8dff-1dc409651d0e" />


(On Windows this looks slightly different — plain-text labels like `Time:`/`Size:` and a colored `●` instead of emoji, since Windows' terminal support can't render most of them. Functionally identical either way; see the Windows screenshot above.)

The mockup above is the single-column view (a narrow terminal, or a small `models.txt`). On a wide enough terminal, rooms automatically arrange into multiple side-by-side columns instead — no configuration needed, it just uses however much width is available. If a list is large enough to still overflow every column, a `(+N more not shown)` note appears in the footer rather than quietly dropping them.

<img width="1887" height="918" alt="Linux_TUI" src="https://github.com/user-attachments/assets/1d815fb1-b201-4f26-958c-b77f83ba1bcc" />

Press `q` to stop all downloads and exit.

---

## Live Model List

Chaturdown reads the list of usernames to watch from `models.txt`, in the same folder as the script:

```
# One username per line. Blank lines and lines starting with # are ignored.
interval=120
stop_removed=false

model_username_1
model_username_2
```

- **Add or remove usernames anytime** — save the file and Chaturdown picks up the change automatically, no restart needed. New usernames start getting polled right away.
- **`interval=N`** (optional) sets how often, in seconds, Chaturdown re-checks the file for changes. If omitted, it defaults to `DEFAULT_MODELS_RELOAD_INTERVAL` in the script (120s / 2 minutes). You can change this value later too — it takes effect on the next check, no restart required.
- **`stop_removed=true`** (optional, defaults to `false`) controls what happens when you remove a username that's currently downloading:
  - `false` (default) — the in-progress download is left alone and finishes naturally; only new activity for that username stops being watched.
  - `true` — the download is stopped immediately (same graceful SIGINT-then-kill behavior as a normal stall/interrupt) as soon as the removal is detected.
- If `models.txt` is deleted or ends up empty while Chaturdown is running, it keeps using the last known-good list and shows a warning in the status bar, rather than dropping every room.
- If the file is missing entirely on startup, Chaturdown won't launch — add at least one username first.

**Note:** there's a small delay between saving the file and the change actually appearing — Chaturdown reads on a timer (`interval=N`), it doesn't watch the file live. A one- or few-second gap between the interval elapsing and the update showing up in the TUI is normal.

---

## Proxy

Most people don't need this — leave it blank and Chaturdown behaves exactly as before. Only needed if Chaturbate/Cloudflare still blocks your connection even with valid, fresh cookies and a correctly matching `USER_AGENT`.

Full details, including the `PROXY` config option: see [Proxy](https://github.com/reveler-hub/Chaturdown/wiki/Proxy) on the wiki.

---

## Advanced Mode

**You almost certainly don't need this.** Chaturdown works completely fine, indefinitely, on plain `models.txt` watching alone. A further set of optional, off-by-default settings exists for specific situations — watching enough rooms to hit rate limits, splitting long recordings, low disk space, custom filenames, extra dashboard info.

Full details: see [Advanced Mode](https://github.com/reveler-hub/Chaturdown/wiki/Advanced-Mode) on the wiki.

---

## Running in the Background

For always-on use (servers, SBCs, etc.), run Chaturdown inside `tmux` or `screen` on Linux/macOS so it keeps running after you disconnect; on Windows, minimize the console window instead (see the wiki for the WSL option if you want true detach/reattach there too).

Full details: see [Running in the Background](https://github.com/reveler-hub/Chaturdown/wiki/Running-in-the-Background) on the wiki.

---

## Output Structure

```
chaturdown/
├── Chaturdown.py
|── Chaturdown_Venv
├── setup.sh                     # Linux/macOS setup
├── setup_windows.bat            # Windows setup
├── requirements.txt
├── models.txt                   # usernames to watch, checked automatically for changes
├── Chaturdown_Cookies.txt       # your exported browser cookies
├── Chaturdown_Settings.txt      # your User-Agent (saved by setup) and optional IMPERSONATE
├── Chaturdown_logs.txt          # rolling 2-day download history
├── Chaturdown_recordings.log    # one line per finished recording: length, size, why it ended
├── Chaturdown_ytdlp_errors.log  # output of recordings that failed, for troubleshooting
├── native_fetch.py              # built-in stream downloader, used by default on Linux/macOS
└── Videos/
    ├── model_username_1/
    │   ├── model_username_1_001.mkv
    │   └── model_username_1_002.mkv
    └── model_username_2/
        └── model_username_2_001.mkv
```

---

## Troubleshooting

**Status bar shows "Cloudflare blocked" / 403 Forbidden** — Almost always a missing or mismatched User-Agent: it's required, and must exactly match the browser you exported cookies from — not the OS actually running the script. Run setup again (`./setup.sh` or `setup_windows.bat`) to check or change it; it shows the one currently saved (see [Add cookies and set your User-Agent](#add-cookies-and-set-your-user-agent)). If it's already set correctly and the cookies are freshly exported, see [Proxy](https://github.com/reveler-hub/Chaturdown/wiki/Proxy) — you may also need one.

#### Recording fails with 403 Forbidden

If a room shows as live but the recording fails or stops straight away with `403 Forbidden`, it's Chaturbate's video servers rejecting the connection, not your cookies or User-Agent:

1. Make sure you're on the latest Chaturdown and have run setup again, so `curl_cffi` is installed. The native fetcher is on by default on Linux/macOS (`USE_NATIVE_FETCHER` in `Chaturdown.py`). On Windows, which records with yt-dlp, update yt-dlp instead (`Chaturdown_Venv\Scripts\pip install --upgrade yt-dlp`) and check [yt-dlp#18231](https://github.com/yt-dlp/yt-dlp/issues/18231).
2. If it still fails, try a different browser to impersonate: add `IMPERSONATE = chrome` (or `safari`) to `Chaturdown_Settings.txt`. Chaturbate has been changing which connections it accepts, so the one that works can change over time.

For every other error message (missing cookie file, no usernames found, blank emoji squares, ffmpeg not found, stalled downloads, etc.): see [Troubleshooting](https://github.com/reveler-hub/Chaturdown/wiki/Troubleshooting) on the wiki.

---

## Disclaimer

This tool is intended for educational and research purposes only. Recording streams without the consent of the broadcaster may violate Chaturbate's Terms of Service and applicable laws in your jurisdiction. Use responsibly and at your own risk.
