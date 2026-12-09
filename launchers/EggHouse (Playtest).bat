@echo off
rem EggHouse playtest: High graphics plus the developer panel (F3) and playtest speed (F5 / F6).
cd /d "%~dp0"
start "" "EggHouse.exe" --rendering-method forward_plus -- --dev
