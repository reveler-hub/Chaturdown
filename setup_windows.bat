@echo off
rem Chaturdown (Windows) - Setup
rem
rem Double-click this file, or run it from a terminal. It's safe to run
rem again at any time (e.g. to change your User-Agent or to reinstall
rem dependencies). Nothing is installed without asking you first.
rem
rem Note: uses goto-based flow and !delayed! expansion on purpose - a
rem User-Agent string contains parentheses, which break cmd's ( ) blocks.

setlocal EnableExtensions EnableDelayedExpansion
cd /d "%~dp0"

set "VENV=Chaturdown_Venv"
set "VENV_PY=Chaturdown_Venv\Scripts\python.exe"
set "COOKIES_FILE=Chaturdown_Cookies.txt"
set "SETTINGS_FILE=Chaturdown_Settings.txt"
rem Python that uv downloads if needed. Pinned (not "latest") so a brand-new
rem Python release can't arrive before windows-curses supports it, and x64
rem even on ARM64 Windows (runs under emulation) for the same reason.
set "UV_PYTHON_REQUEST=cpython-3.13-windows-x86_64-none"

rem windows-curses (draws Chaturdown's screen on Windows) only publishes
rem prebuilt packages for Python 3.10-3.14 on regular x64/x86 builds - no
rem 3.15+, no ARM64, no free-threaded "t" builds - and has no source package
rem to fall back on, so pip fails outright on any other Python.
set "PYCHECK=import sys, sysconfig; ok = (3, 10) <= sys.version_info[:2] <= (3, 14) and sysconfig.get_platform() in ('win-amd64', 'win32') and not sysconfig.get_config_var('Py_GIL_DISABLED'); sys.exit(0 if ok else 1)"

echo Chaturdown (Windows) - Setup
echo.

call :find_uv

set "HAVE_PY=0"
set "PY_DESC="
rem Version + platform of any "python" on PATH, for the message below. Only
rem recorded if it really runs: Windows' Microsoft Store placeholder
rem "python" fails here instead of printing a version.
set "PYVER_FILE=%TEMP%\chaturdown_pyver.txt"
python -c "import sys, sysconfig; print(sys.version.split()[0], sysconfig.get_platform())" > "%PYVER_FILE%" 2>nul && set /p PY_DESC=<"%PYVER_FILE%"
if exist "%PYVER_FILE%" del "%PYVER_FILE%"
python -c "%PYCHECK%" >nul 2>nul && set "HAVE_PY=1"

rem ------------------------------------------------------------
rem 1. Python environment
rem ------------------------------------------------------------
echo [1/4] Python environment

if exist "%VENV%\" if not exist "%VENV_PY%" goto :broken_venv
if exist "%VENV_PY%" goto :check_existing_venv

:pick_python
if defined UV goto :create_uv
if "%HAVE_PY%"=="1" goto :create_py
if defined PY_DESC goto :py_unsupported
goto :offer_uv

:check_existing_venv
"%VENV_PY%" -c "%PYCHECK%" >nul 2>nul || goto :venv_unsupported
echo   %VENV% already exists - reusing it.
goto :packages

:venv_unsupported
echo   %VENV% was made with a Python that windows-curses doesn't support -
echo   probably by an earlier setup run that failed. It needs recreating.
choice /c YN /m "  Delete %VENV% and create a new one"
if errorlevel 2 goto :venv_kept
rmdir /s /q "%VENV%"
if exist "%VENV%\" goto :venv_kept
goto :pick_python

:py_unsupported
echo   Found Python !PY_DESC!, but Chaturdown can't use it on Windows:
echo   windows-curses, which draws Chaturdown's screen, only supports
echo   Python 3.10 to 3.14 on regular 64-bit or 32-bit Windows.
echo   Your Python stays installed and untouched either way.
goto :offer_uv_choice

:create_py
echo   Creating %VENV% with system Python...
python -m venv "%VENV%"
if not errorlevel 1 goto :packages
echo   [WARNING] Python could not create the virtual environment.
if exist "%VENV%\" rmdir /s /q "%VENV%"
goto :offer_uv

:offer_uv
echo.
echo   Chaturdown needs Python 3.10 to 3.14, which wasn't found.

:offer_uv_choice
echo   The easiest fix is "uv", a small tool that downloads its own
echo   private copy of Python just for Chaturdown - no installer, and no
echo   "Add python.exe to PATH" checkbox to remember.
echo   More info: https://docs.astral.sh/uv/
echo.
where winget >nul 2>nul || goto :no_winget
choice /c YN /m "  Install uv now"
if errorlevel 2 goto :no_python
winget install --id astral-sh.uv -e --accept-source-agreements --accept-package-agreements
if errorlevel 1 goto :uv_failed
call :find_uv after_install
if not defined UV goto :uv_not_found
goto :create_uv

:create_uv
echo   Creating %VENV% with uv...
rem --seed puts pip inside the venv: Chaturdown's daily yt-dlp
rem auto-update runs "python -m pip", and uv venvs have no pip without it.
"!UV!" venv --seed --python %UV_PYTHON_REQUEST% "%VENV%"
if errorlevel 1 goto :uv_failed
goto :packages

rem ------------------------------------------------------------
rem 2. Python packages
rem ------------------------------------------------------------
:packages
echo.
echo [2/4] Python packages - requests, yt-dlp, windows-curses
if not defined UV goto :packages_pip
"!UV!" pip install --python "%VENV_PY%" --upgrade -r requirements.txt
if errorlevel 1 goto :packages_failed
goto :ffmpeg

:packages_pip
"%VENV_PY%" -m pip install --upgrade pip -q
"%VENV_PY%" -m pip install --upgrade -r requirements.txt
if errorlevel 1 goto :packages_failed
goto :ffmpeg

rem ------------------------------------------------------------
rem 3. ffmpeg
rem ------------------------------------------------------------
:ffmpeg
echo.
echo [3/4] ffmpeg
set "FFMPEG_NEW=0"
where ffmpeg >nul 2>nul && goto :ffmpeg_found
echo   ffmpeg isn't installed. Chaturdown needs it to record streams.
where winget >nul 2>nul || goto :ffmpeg_manual
choice /c YN /m "  Install ffmpeg now with winget"
if errorlevel 2 goto :ffmpeg_manual
winget install --id Gyan.FFmpeg -e --accept-source-agreements --accept-package-agreements
if errorlevel 1 goto :ffmpeg_manual
set "FFMPEG_NEW=1"
goto :ua

:ffmpeg_found
echo   Found ffmpeg.
goto :ua

:ffmpeg_manual
echo   [WARNING] ffmpeg still isn't installed. Install it before running
echo             Chaturdown: open a terminal and run   winget install ffmpeg
echo             or get a build from https://www.gyan.dev/ffmpeg/builds/
echo             and add its bin\ folder to PATH.
goto :ua

rem ------------------------------------------------------------
rem 4. Cookies and User-Agent
rem ------------------------------------------------------------
:ua
echo.
echo [4/4] Cookies and User-Agent

set "CUR_UA="
if exist "%SETTINGS_FILE%" for /f "tokens=1,* delims==" %%a in ('findstr /b /c:"USER_AGENT" "%SETTINGS_FILE%"') do set "CUR_UA=%%b"
if defined CUR_UA for /f "tokens=*" %%x in ("!CUR_UA!") do set "CUR_UA=%%x"

set "NEW_UA="
if defined CUR_UA goto :ua_have

echo   Chaturbate needs the User-Agent of the browser you export your
echo   cookies from, or it blocks every request - 403 Forbidden.
echo   Open https://whatsmyua.info/ in THAT browser and copy the text at
echo   the top - it starts with "Mozilla/5.0".
set /p "NEW_UA=  Paste it here, or press Enter to skip for now: "
goto :ua_save

:ua_have
echo   Current User-Agent: !CUR_UA!
choice /c YN /m "  Keep it"
if errorlevel 2 set /p "NEW_UA=  Paste the new User-Agent: "
goto :ua_save

:ua_save
if not defined NEW_UA goto :ua_done
set "NEW_UA=!NEW_UA:"=!"
for /f "tokens=*" %%x in ("!NEW_UA!") do set "NEW_UA=%%x"
if not defined NEW_UA goto :ua_done
if /i not "!NEW_UA:~0,8!"=="Mozilla/" echo   [WARNING] That doesn't start with "Mozilla/" - double-check you copied the whole thing.

set "TMPF=%SETTINGS_FILE%.tmp"
if exist "%SETTINGS_FILE%" goto :ua_keep_other_lines
> "%TMPF%" echo # Chaturdown settings - written by setup.sh / setup_windows.bat.
>> "%TMPF%" echo # Values here take priority over the same setting in Chaturdown.py.
>> "%TMPF%" echo # Run setup again to change them, or edit this file directly.
goto :ua_write

:ua_keep_other_lines
findstr /v /b /c:"USER_AGENT" "%SETTINGS_FILE%" > "%TMPF%"

:ua_write
>> "%TMPF%" echo USER_AGENT = !NEW_UA!
move /y "%TMPF%" "%SETTINGS_FILE%" >nul
echo   Saved to %SETTINGS_FILE%
set "CUR_UA=!NEW_UA!"

:ua_done
if not defined CUR_UA echo   [WARNING] No User-Agent saved yet - run setup again once you have it.

set "COOKIES_OK=0"
if exist "%COOKIES_FILE%" for %%f in ("%COOKIES_FILE%") do if %%~zf GEQ 100 set "COOKIES_OK=1"
if "%COOKIES_OK%"=="1" echo   Found %COOKIES_FILE%

rem ------------------------------------------------------------
rem Done
rem ------------------------------------------------------------
echo.
echo Setup complete!
echo.
if "%COOKIES_OK%"=="1" goto :final_steps
echo One thing left to do by hand - export your cookies:
echo   1. In the SAME browser as the User-Agent above, install the
echo      "Get cookies.txt LOCALLY" extension - Chrome or Firefox.
echo   2. Log in to chaturbate.com and export cookies for that site.
echo   3. Save the file as %COOKIES_FILE% in this folder:
echo      %CD%
echo.

:final_steps
echo Then add usernames to models.txt and double-click Chaturdown.py to start.
if "%FFMPEG_NEW%"=="1" echo Close any open terminal windows first so they pick up the new ffmpeg install.
echo.
pause
endlocal
exit /b 0

rem ------------------------------------------------------------
rem Helpers and error exits
rem ------------------------------------------------------------
:find_uv
rem %1 = "after_install" when uv was just installed by this script.
set "UV="
for /f "delims=" %%p in ('where uv 2^>nul') do if not defined UV set "UV=%%p"
if defined UV exit /b 0
rem An installer adds uv to PATH in the registry, but this window still has
rem the PATH it started with - reload it the way a new window would.
if "%~1"=="after_install" call :refresh_path
for /f "delims=" %%p in ('where uv 2^>nul') do if not defined UV set "UV=%%p"
rem Fallbacks: where winget / Astral's installer usually put uv.
if not defined UV if exist "%LOCALAPPDATA%\Microsoft\WinGet\Links\uv.exe" set "UV=%LOCALAPPDATA%\Microsoft\WinGet\Links\uv.exe"
if not defined UV if exist "%USERPROFILE%\.local\bin\uv.exe" set "UV=%USERPROFILE%\.local\bin\uv.exe"
if not defined UV if exist "%LOCALAPPDATA%\Microsoft\WinGet\Packages\" for /f "delims=" %%p in ('where /r "%LOCALAPPDATA%\Microsoft\WinGet\Packages" uv.exe 2^>nul') do if not defined UV set "UV=%%p"
exit /b 0

:refresh_path
rem Rebuild PATH from the machine + user values in the registry. "call set"
rem expands the %USERPROFILE%-style references those values contain.
set "SYS_PATH="
set "USR_PATH="
for /f "tokens=2,*" %%a in ('reg query "HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Environment" /v Path 2^>nul') do set "SYS_PATH=%%b"
for /f "tokens=2,*" %%a in ('reg query "HKCU\Environment" /v Path 2^>nul') do set "USR_PATH=%%b"
if not defined SYS_PATH exit /b 0
call set "PATH=!SYS_PATH!;!USR_PATH!"
exit /b 0

:venv_kept
echo [ERROR] %VENV% was kept. Delete the %VENV% folder yourself and run
echo         setup again.
goto :error

:broken_venv
echo [ERROR] %VENV%\ exists but looks broken - no %VENV_PY%.
echo         Delete the %VENV% folder and run setup again.
goto :error

:no_winget
echo [ERROR] winget isn't available, so uv can't be installed automatically.
echo         Install either one yourself, then run setup again:
echo           - uv:     https://docs.astral.sh/uv/getting-started/installation/
echo           - Python 3.10 to 3.14: https://www.python.org/downloads/windows/
echo                     tick "Add python.exe to PATH" in the installer
goto :error

:no_python
echo [ERROR] Install uv, or Python 3.10 to 3.14 from
echo         https://www.python.org/downloads/windows/ - pick 3.14 or older,
echo         not the newest, and tick "Add python.exe to PATH" in the
echo         installer. Then run setup again.
goto :error

:uv_failed
echo [ERROR] uv could not be installed or could not create %VENV%.
echo         See the output above.
goto :error

:uv_not_found
echo [ERROR] uv was installed but this window can't find it yet.
echo         Close this window and run setup_windows.bat again.
goto :error

:packages_failed
echo [ERROR] Installing Python packages failed. See the output above.
goto :error

:error
echo.
echo Setup did not finish. See the error above.
echo.
pause
endlocal
exit /b 1
