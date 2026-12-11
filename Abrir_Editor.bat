@echo off
cd /d "%~dp0"
start "" "%~dp0..\Godot4\Godot_v4.3-stable_win64.exe" --editor --path "%~dp0."
