#!/usr/bin/env bash
# Chaturdown — setup for Linux / macOS.
#
# Run it from anywhere: ./setup.sh
# It's safe to run again at any time (e.g. to change your User-Agent or
# to reinstall dependencies). Nothing is installed system-wide without
# asking you first.

set -euo pipefail
cd "$(dirname "$0")"

VENV="Chaturdown_Venv"
VENV_PY="$VENV/bin/python3"
COOKIES_FILE="Chaturdown_Cookies.txt"
SETTINGS_FILE="Chaturdown_Settings.txt"
# uv's default hardlinking just prints a warning when this folder is on
# a different drive than uv's cache — copying is fine for 3 packages.
export UV_LINK_MODE="${UV_LINK_MODE:-copy}"

# ------------------------------------------------------------
# Helpers
# ------------------------------------------------------------
info() { echo "  $*"; }
warn() { echo "  ⚠️  $*"; }
fail() { echo ""; echo "❌ $*"; echo ""; echo "Setup did not finish."; exit 1; }

# ask "Question?" -> true for yes (Enter = yes). No terminal = no.
ask() {
    local reply
    read -r -p "  $1 [Y/n] " reply || return 1
    [[ -z "$reply" || "$reply" =~ ^[Yy] ]]
}

if [[ $EUID -eq 0 ]]; then SUDO=""; else SUDO="sudo"; fi

pkg_manager() {
    if command -v brew >/dev/null 2>&1; then echo brew
    elif command -v apt-get >/dev/null 2>&1; then echo apt
    elif command -v dnf >/dev/null 2>&1; then echo dnf
    elif command -v pacman >/dev/null 2>&1; then echo pacman
    else echo none
    fi
}

# pkg_install <package> — install with the system package manager.
# Callers run it with stdin from /dev/null so a package's own setup
# questions (e.g. tzdata asking for a time zone on minimal Debian/Ubuntu)
# can't swallow the answers meant for setup.sh's prompts. sudo still
# asks for the password — it reads that from the terminal directly.
# DEBIAN_FRONTEND goes through `env` because sudo strips it otherwise.
pkg_install() {
    case "$(pkg_manager)" in
        brew)   brew install "$1" ;;
        apt)    $SUDO apt-get update &&
                $SUDO env DEBIAN_FRONTEND=noninteractive apt-get install -y "$1" ;;
        dnf)    $SUDO dnf install -y "$1" ;;
        pacman) $SUDO pacman -S --needed --noconfirm "$1" ;;
        *)      return 1 ;;
    esac
}

find_uv() {
    if command -v uv >/dev/null 2>&1; then command -v uv; return 0; fi
    # Where Astral's installer puts it — not on PATH until a new terminal.
    for p in "$HOME/.local/bin/uv" "$HOME/.cargo/bin/uv"; do
        if [[ -x "$p" ]]; then echo "$p"; return 0; fi
    done
    return 1
}

good_python() {
    command -v python3 >/dev/null 2>&1 &&
        python3 -c 'import sys; sys.exit(sys.version_info < (3, 10))' 2>/dev/null
}

install_uv() {
    case "$(pkg_manager)" in
        brew)   brew install uv ;;
        pacman) $SUDO pacman -S --needed --noconfirm uv ;;
        *)
            if command -v curl >/dev/null 2>&1; then
                curl -LsSf https://astral.sh/uv/install.sh | sh
            elif command -v wget >/dev/null 2>&1; then
                wget -qO- https://astral.sh/uv/install.sh | sh
            else
                return 1
            fi
            ;;
    esac
}

echo "🚀 Chaturdown — Setup"
echo ""

# ------------------------------------------------------------
# 1. Python environment (Chaturdown_Venv)
# ------------------------------------------------------------
echo "[1/4] Python environment"

UV="$(find_uv || true)"

if [[ -d "$VENV" && ! -x "$VENV_PY" ]]; then
    fail "$VENV/ exists but looks broken (no $VENV_PY).
   Delete the $VENV folder and run ./setup.sh again."
fi

if [[ ! -d "$VENV" ]]; then
    created=false

    # Plain Python first if it's new enough — same as setup always did.
    if [[ -z "$UV" ]] && good_python; then
        info "Creating $VENV with $(python3 --version)..."
        if python3 -m venv "$VENV" 2>/dev/null; then
            created=true
        else
            # Typical on Debian/Ubuntu: python3-venv isn't installed.
            rm -rf "$VENV"
            warn "Python's venv module isn't available on this system."
        fi
    fi

    if ! $created && [[ -z "$UV" ]]; then
        echo ""
        info "Chaturdown needs Python 3.10+ with venv support, which wasn't found."
        info "The easiest fix is 'uv', a small tool that downloads its own"
        info "private copy of Python just for Chaturdown (nothing else on"
        info "your system is changed). More info: https://docs.astral.sh/uv/"
        if ask "Install uv now?"; then
            install_uv </dev/null || fail "Could not install uv automatically.
   Install it yourself (https://docs.astral.sh/uv/getting-started/installation/)
   or install Python 3.10+ with venv support, then run ./setup.sh again."
            UV="$(find_uv || true)"
            [[ -n "$UV" ]] || fail "uv was installed but couldn't be found. Open a new terminal and run ./setup.sh again."
        else
            fail "Install Python 3.10+ (with python3-venv on Debian/Ubuntu) or uv, then run ./setup.sh again."
        fi
    fi

    if ! $created; then
        info "Creating $VENV with uv..."
        # --seed puts pip inside the venv: Chaturdown's daily yt-dlp
        # auto-update runs 'python -m pip', and uv venvs have no pip
        # without it.
        "$UV" venv --seed --python ">=3.10" "$VENV" ||
            fail "uv could not create $VENV. See the output above."
    fi
else
    info "$VENV already exists — reusing it."
fi

# ------------------------------------------------------------
# 2. Python packages
# ------------------------------------------------------------
echo ""
echo "[2/4] Python packages (requests, yt-dlp)"
if [[ -n "$UV" ]]; then
    "$UV" pip install --python "$VENV_PY" --upgrade -r requirements.txt ||
        fail "Installing Python packages failed. See the output above."
else
    "$VENV_PY" -m pip install --upgrade pip -q
    "$VENV_PY" -m pip install --upgrade -r requirements.txt ||
        fail "Installing Python packages failed. See the output above."
fi

# ------------------------------------------------------------
# 3. ffmpeg
# ------------------------------------------------------------
echo ""
echo "[3/4] ffmpeg"
if command -v ffmpeg >/dev/null 2>&1; then
    info "Found: $(command -v ffmpeg)"
else
    info "ffmpeg isn't installed. Chaturdown needs it to record streams."
    pm="$(pkg_manager)"
    if [[ "$pm" != none ]] && ask "Install ffmpeg now with $pm?${SUDO:+ (asks for your password)}"; then
        pkg_install ffmpeg </dev/null || warn "ffmpeg install failed — see the output above."
    fi
    if ! command -v ffmpeg >/dev/null 2>&1; then
        warn "ffmpeg still isn't installed. Install it with your system's"
        warn "package manager before running Chaturdown (e.g. 'sudo apt install ffmpeg')."
    fi
fi

# ------------------------------------------------------------
# 4. Cookies and User-Agent
# ------------------------------------------------------------
echo ""
echo "[4/4] Cookies and User-Agent"

current_ua=""
if [[ -f "$SETTINGS_FILE" ]]; then
    current_ua="$(sed -n 's/^[[:space:]]*USER_AGENT[[:space:]]*=[[:space:]]*//p' "$SETTINGS_FILE" | tail -n 1)"
fi

new_ua=""
if [[ -n "$current_ua" ]]; then
    info "Current User-Agent: $current_ua"
    if ! ask "Keep it?"; then
        read -r -p "  Paste the new User-Agent: " new_ua || true
    fi
else
    info "Chaturbate needs the User-Agent of the browser you export your"
    info "cookies from, or it blocks every request (403 Forbidden)."
    info "Open https://whatsmyua.info/ in THAT browser and copy the text at"
    info "the top (it starts with 'Mozilla/5.0')."
    read -r -p "  Paste it here (or press Enter to skip for now): " new_ua || true
fi

# Trim whitespace and any surrounding quotes from the pasted value.
new_ua="$(printf '%s' "$new_ua" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' -e 's/^"\(.*\)"$/\1/' -e "s/^'\(.*\)'$/\1/")"

if [[ -n "$new_ua" ]]; then
    [[ "$new_ua" == Mozilla/* ]] || warn "That doesn't start with 'Mozilla/' — double-check you copied the whole thing."
    tmp="$(mktemp)"
    if [[ -f "$SETTINGS_FILE" ]]; then
        grep -v '^[[:space:]]*USER_AGENT[[:space:]]*=' "$SETTINGS_FILE" > "$tmp" || true
    else
        {
            echo "# Chaturdown settings — written by setup.sh / setup_windows.bat."
            echo "# Values here take priority over the same setting in Chaturdown.py."
            echo "# Run setup again to change them, or edit this file directly."
        } > "$tmp"
    fi
    echo "USER_AGENT = $new_ua" >> "$tmp"
    mv "$tmp" "$SETTINGS_FILE"
    info "Saved to $SETTINGS_FILE"
elif [[ -z "$current_ua" ]]; then
    warn "No User-Agent saved yet — run ./setup.sh again once you have it."
fi

cookies_ok=false
if [[ -f "$COOKIES_FILE" ]] && [[ "$(wc -c < "$COOKIES_FILE")" -ge 100 ]]; then
    cookies_ok=true
    info "Found $COOKIES_FILE"
fi

echo ""
echo "✅ Setup complete!"
echo ""
if ! $cookies_ok; then
    echo "One thing left to do by hand — export your cookies:"
    echo "  1. In the SAME browser as the User-Agent above, install the"
    echo "     'Get cookies.txt LOCALLY' extension (Chrome or Firefox)."
    echo "  2. Log in to chaturbate.com and export cookies for that site."
    echo "  3. Save the file as '$COOKIES_FILE' in this folder:"
    echo "     $(pwd)"
    echo ""
fi
echo "Then add usernames to models.txt and start Chaturdown with:"
echo "  ./Chaturdown.py"
