@echo off
setlocal
cd /d "%~dp0.."
PortRoyalAtlantic.exe --rendering-method gl_compatibility --resolution 1280x720 --audio-driver Dummy --script "%~dp0port_views.gd"
if errorlevel 1 exit /b 1
start "" "%APPDATA%\Godot\app_userdata\Port Royal Atlantic\terrain-reviews"
