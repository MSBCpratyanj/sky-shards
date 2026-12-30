"""Puts the packed game into the folder play/, in pieces that GitHub accepts (it refuses files of more than 100 MB).

    python tools/make_game.py
    python tools/share_game.py

On the other PC: get the folder play/ and double-click PLAY.bat. It joins the pieces, checks them, unpacks the game and starts it.
"""
import glob, hashlib, os, sys

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
source, out = os.path.join(root, 'build', 'SkyShards.zip'), os.path.join(root, 'play')
PIECE = 45 * 1024 * 1024
if not os.path.exists(source): sys.exit('Run tools/make_game.py first')
os.makedirs(out, exist_ok=True)
open(os.path.join(out, '.gdignore'), 'w').close()  # Godot leaves this folder alone
for old in glob.glob(os.path.join(out, 'SkyShards.zip.*')): os.remove(old)
data = open(source, 'rb').read()
names = []
for i in range(0, len(data), PIECE):
    names.append('SkyShards.zip.%03d' % (len(names) + 1))
    open(os.path.join(out, names[-1]), 'wb').write(data[i:i + PIECE])
bat = '''@echo off
setlocal
cd /d "%~dp0"
set SUM={sum}
if exist "SkyShards\\version.txt" (
  findstr /c:"%SUM%" "SkyShards\\version.txt" >nul && goto start
)
echo Joining the pieces of Sky Shards...
copy /b {join} SkyShards.zip >nul || goto broken
certutil -hashfile SkyShards.zip SHA256 | findstr /i /c:"%SUM%" >nul || goto broken
echo Unpacking, this takes a moment...
"%SystemRoot%\\System32\\tar.exe" -xf SkyShards.zip || goto broken
del SkyShards.zip
echo %SUM%>"SkyShards\\version.txt"
:start
if "%1"=="unpack" exit /b 0
start "" "SkyShards\\SkyShards.exe"
exit /b 0
:broken
echo.
echo Something is missing or damaged. Please download the whole folder "play" again.
if exist SkyShards.zip del SkyShards.zip
if not "%1"=="unpack" pause
exit /b 1
'''.format(sum=hashlib.sha256(data).hexdigest(), join=' + '.join(names))
open(os.path.join(out, 'PLAY.bat'), 'w', newline='\r\n').write(bat)
open(os.path.join(out, 'README.md'), 'w', encoding='utf8', newline='').write('''# Play Sky Shards

1. Get this folder: on GitHub choose the branch, then **Code > Download ZIP**, and unpack it. (Or `git pull`.)
2. Double-click **PLAY.bat**. The first time it joins the pieces and unpacks the game into `play/SkyShards`; then it starts.
   Windows may say "Windows protected your PC", because the game is not signed: "More info", then "Run anyway".

Needs Windows 10 or 11 (64 bit), about 1.5 GB of space, and Vulkan or OpenGL 3.3. No internet, no installation.
**Too slow?** Esc > Graphics > a lower preset. **Controls:** F1. More: `SkyShards/README.txt`.

To go on with the home from another PC, copy `home.json` from `%APPDATA%\\Godot\\app_userdata\\Sky Shards` to the same folder,
and the folder `homes` too if there is more than one.

Made by `tools/make_game.py` and `tools/share_game.py`.
''')
print('%d pieces, %.1f MB' % (len(names), len(data) / 1e6))
