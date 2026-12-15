@echo off
cd /d "%~dp0"
gaz_probe.exe guide
if errorlevel 1 echo Test failed with code %errorlevel%. See the test guide.
pause
