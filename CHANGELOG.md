# Changelog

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
- **Windows:** recording still won't work for now. The native fetcher relies on a feature Windows doesn't have (named pipes via `os.mkfifo`), and the yt-dlp engine stays blocked until yt-dlp is fixed upstream. Running Chaturdown under WSL works in the meantime.

### Unchanged

- Live detection, the dashboard, file naming, logs and the output format are all unchanged.
- Your cookies and User-Agent are still needed, exactly as before, for checking whether rooms are live.
- To go back to the old engine (for example once yt-dlp ships a fix), set `USE_NATIVE_FETCHER = False` in `Chaturdown.py`.
