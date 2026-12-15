@echo off
setlocal
cd /d "%~dp0build\windows" || goto missing
if not exist "..\..\sdk\bin\adl.exe" goto missing
if not exist "GazOnline.swf" goto missing
choice /C 12 /M "Open primary window (1) or second local seat (2)"
if errorlevel 3 exit /b 1
if errorlevel 2 (
    "..\..\sdk\bin\adl.exe" -profile extendedDesktop second.xml
) else (
    "..\..\sdk\bin\adl.exe" -profile extendedDesktop app.xml
)
if errorlevel 1 pause
exit /b
:missing
echo Prepare your local Windows test folder first. See docs\alpha-qa.md.
pause
exit /b 1
