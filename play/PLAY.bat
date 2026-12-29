@echo off
setlocal
cd /d "%~dp0"
set SUM=3b59cf5fb70e304812dd8d2039d9ddd5553022001a7006fe6efb066274e4c293
if exist "SkyShards\version.txt" (
  findstr /c:"%SUM%" "SkyShards\version.txt" >nul && goto start
)
echo Joining the pieces of Sky Shards...
copy /b SkyShards.zip.001 + SkyShards.zip.002 + SkyShards.zip.003 + SkyShards.zip.004 + SkyShards.zip.005 + SkyShards.zip.006 SkyShards.zip >nul || goto broken
certutil -hashfile SkyShards.zip SHA256 | findstr /i /c:"%SUM%" >nul || goto broken
echo Unpacking, this takes a moment...
"%SystemRoot%\System32\tar.exe" -xf SkyShards.zip || goto broken
del SkyShards.zip
echo %SUM%>"SkyShards\version.txt"
:start
if "%1"=="unpack" exit /b 0
start "" "SkyShards\SkyShards.exe"
exit /b 0
:broken
echo.
echo Something is missing or damaged. Please download the whole folder "play" again.
if exist SkyShards.zip del SkyShards.zip
if not "%1"=="unpack" pause
exit /b 1
