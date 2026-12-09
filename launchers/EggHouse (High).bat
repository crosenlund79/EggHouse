@echo off
rem EggHouse - High graphics (Forward+ renderer, Vulkan/Direct3D 12)
cd /d "%~dp0"
start "" "EggHouse.exe" --rendering-method forward_plus
