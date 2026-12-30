# Changelog

## V5.3.4 — Bug Fix (December 2026)

Fixes file numbering when finished recordings are moved to another folder (`MOVED_DIR`):

* **Recordings keep counting up instead of all being numbered 001.** Chaturdown picks the next number by looking at the recordings already in the download folder. With `MOVED_DIR` set, each finished file is moved out of that folder, so the next recording found nothing there and started again at `001`. Every recording ended up as `name_001.mkv`, and the moved copies were renamed `name_001_02.mkv`, `name_001_03.mkv` and so on to avoid overwriting each other. Chaturdown now also checks the folder files are moved to and carries on from the highest number in either place.

Works with both `MOVED_DIR` layouts (per-streamer folders or one shared folder). Files already named like `name_001_02.mkv` are left as they are; new recordings continue from the highest normal number. If the `MOVED_DIR` folder can't be reached when a recording starts, that recording is numbered as before and nothing gets overwritten.

Only affects setups with `MOVED_DIR` set. No configuration changes needed.

## V5.3.3 — Bug Fixes (December 2026)

Fixes for the native fetcher (Linux/macOS), found by going through a few days of error logs:

* **A restarted stream no longer splits the recording with gaps.** When a broadcaster's stream restarts, its segment numbers start over. The fetcher kept asking for the next number from the old stream, and the server answered `400 Bad Request` every time. After 60 seconds it gave up, and the next check started a new file a minute or two later. One show was split into about 20 files with gaps of a few minutes between them. The fetcher now spots the restart within a second, finishes the file, and Chaturdown starts the next file straight away.
* **The end of a show is no longer reported as a failure.** When a room went offline, private or hidden, the fetcher waited 60 seconds and exited with an error, so most entries in `Chaturdown_ytdlp_errors.log` were ordinary endings, and the status bar said "yt-dlp failed". It now stops as soon as the show ends, without an error. The status bar also names the engine that actually failed (native_fetch or yt-dlp).

Logging:

* **New `Chaturdown_recordings.log`:** one line per finished recording, with its length, size and why it ended (ended, restarted, stall, size or duration limit, failed…), plus the fetcher's segment counts. Pruned after 2 days, like the other logs.
* **Clearer error-log entries:** ffmpeg's progress lines are left out, each line has the time of day, and the first problem lines are kept even when a long run of retries follows them, so an entry shows how the trouble started.
* **Skipped segments are counted:** when the fetcher falls behind and has to skip segments, the count now appears in its summary and in the recordings log.

No configuration changes needed. Windows (yt-dlp) gets the new recordings log and error-log format too.

## V5.3.2 — Bug Fix (December 2026)

Fixes rooms that are live but never record, on Linux/macOS (the native fetcher):

* **Recordings starting at the same moment no longer fail together.** When two rooms came online in the same check, both recordings started in the same second. Their connections sometimes failed with `TLS13_DOWNGRADE`, so both gave up, were retried together on the next check, and collided again, over and over. Chaturdown now waits a random 1.5–4 seconds between starting recordings.
* **The first connection is retried.** Getting the stream link and the stream's playlist are now retried up to 5 times, with a random 1.5–4 second wait, instead of giving up on the first failure.

Windows isn't affected (it records through yt-dlp). No configuration changes needed.

## V5.3.1 — Bug Fixes (December 2026)

Two small fixes to how Chaturdown reads your cookies file:

* **HttpOnly cookies are no longer skipped.** Some browser extensions write HttpOnly cookies on lines that start with `#HttpOnly_`. Chaturdown treated those lines as comments and ignored them, both in the live check and in the native fetcher's stream lookup. They're now read like any other cookie. (Recording through yt-dlp, which Windows uses, was never affected.)
* **Cookie domains are matched exactly.** The native fetcher kept any cookie whose domain merely *contained* "chaturbate.com", such as `chaturbate.com.example.net`. It now only uses cookies for `chaturbate.com` and its subdomains. This fixes the code scanning alert `py/incomplete-url-substring-sanitization`.

No configuration changes needed, and there's no need to re-export your cookies.

## December 16, 2026: Windows can record again

Chaturbate has reverted the December 11 change. Its video servers accept ordinary connections again, so plain yt-dlp/ffmpeg records normally (reported in [yt-dlp#18231](https://github.com/yt-dlp/yt-dlp/issues/18231) and confirmed with a test recording on December 17).

- **Windows:** recording works again with no changes. Chaturdown on Windows has always used yt-dlp, so just start it as usual. If you haven't updated yt-dlp for a while, run `Chaturdown_Venv\Scripts\pip install --upgrade yt-dlp`.
- **Linux/macOS:** nothing to do. The native fetcher stays the default, because it keeps working if Chaturbate brings the block back. To use the old yt-dlp engine instead, set `USE_NATIVE_FETCHER = False` in `Chaturdown.py`.
- The README and wiki have their Windows instructions back.

## V5.3 — Recording Fix (December 2026)

### Why this update is needed

On **December 11, 2026**, Chaturbate changed how its video servers (`*.live.mmcdn.com`) accept connections. They now refuse (`403 Forbidden`) any connection that doesn't look like it comes from a real web browser. Two things are checked:

- **The connection's "fingerprint".** Every program that opens a secure (HTTPS) connection introduces itself in a slightly different way, and the server can tell a browser from a script before any data is exchanged. This is **not** the User-Agent: sending a perfect browser User-Agent still gets blocked.
- **`Origin` and `Referer` headers** that say the request comes from chaturbate.com.

Chaturdown's default engine handed the actual download to **ffmpeg** (through yt-dlp), and ffmpeg can't look like a browser. So rooms showed as live, but every recording failed straight away with `403 Forbidden`. Cookies, User-Agent, VPNs and proxies make no difference.

The same break affects everyone using yt-dlp for Chaturbate. It's tracked upstream in [yt-dlp#18231](https://github.com/yt-dlp/yt-dlp/issues/18231), and there's no fix there yet.

### What changed

- **The native fetcher is now the default on Linux and macOS** (`USE_NATIVE_FETCHER`). Instead of letting ffmpeg download the stream, `native_fetch.py` downloads it itself and passes the data to ffmpeg, which only writes the file. Output files and ffmpeg settings are exactly the same as before.
- **The native fetcher now impersonates a real browser.** It uses the [`curl_cffi`](https://github.com/lexiforest/curl_cffi) library, which makes its connections look like a browser's, and sends the required `Origin`/`Referer` headers. This is what gets past the 403.
- **New setting: `IMPERSONATE`** (default `firefox`). It picks which browser the fetcher pretends to be. It does **not** need to match the browser you exported cookies from, because the video servers never see your cookies. Change it only if 403s come back (Chaturbate has been adjusting which connections it accepts). Set it in `Chaturdown_Settings.txt`, for example `IMPERSONATE = chrome`, or at the top of `Chaturdown.py`. Choices include `firefox`, `chrome`, `safari` and `edge`.
- **More reliable start-up.** When many new browser-style connections open at the same moment, some can fail. The fetcher now retries its first request instead of giving up silently, and starts the audio download a second after the video.
- **New dependency: `curl_cffi`**, added to `requirements.txt`.

### What you need to do

- **Linux/macOS:** update, then run `./setup.sh` again to install `curl_cffi`. That's all.
- **Windows:** ~~recording still won't work for now.~~ Works again since December 16 (see above). The native fetcher relies on a feature Windows doesn't have (named pipes via `os.mkfifo`), so Windows records with yt-dlp.

### Unchanged

- Live detection, the dashboard, file naming, logs and the output format are all unchanged.
- Your cookies and User-Agent are still needed, exactly as before, for checking whether rooms are live.
- To go back to the old engine (for example once yt-dlp ships a fix), set `USE_NATIVE_FETCHER = False` in `Chaturdown.py`.
