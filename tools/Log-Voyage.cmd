@echo off
setlocal
cd /d "%~dp0"
set "PRA_PROFILE_OUTPUT=%~dp0Voyage-frames-%RANDOM%-%RANDOM%.csv"
echo Play normally. The frame log will be saved next to the game.
start "" /wait "PortRoyalAtlantic.exe" -- --log-voyage
