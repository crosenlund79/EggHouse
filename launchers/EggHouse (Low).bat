@echo off
rem EggHouse - Low graphics (Compatibility renderer, OpenGL 3)
rem Use this if the game crashes or shows a black window on your computer.
cd /d "%~dp0"
start "" "EggHouse.exe" --rendering-method gl_compatibility
