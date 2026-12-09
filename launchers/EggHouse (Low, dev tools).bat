@echo off
rem EggHouse with the developer panel (press F3 in game). Low graphics for safety.
cd /d "%~dp0"
start "" "EggHouse.exe" --rendering-method gl_compatibility -- --dev
