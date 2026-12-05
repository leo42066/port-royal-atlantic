@echo off
setlocal
cd /d "%~dp0"
set "PRA_PROFILE_OUTPUT=%TEMP%\Port-Royal-frames-%RANDOM%.txt"
echo Replaying the Charles Town approach. Let the test close itself.
start "" /wait "PortRoyalAtlantic.exe" --disable-vsync -- --measure-trip
if exist "%PRA_PROFILE_OUTPUT%" (start "" notepad.exe "%PRA_PROFILE_OUTPUT%") else (echo No report was written. & pause)
