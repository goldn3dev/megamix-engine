@echo off
rem The libraries are in libraries.sh, for Git Bash: Git has to be installed. It compiles lime too, so do windows-msvc.bat first
for /f "delims=" %%g in ('where git') do if exist "%%~dpg../bin/bash.exe" set "git=%%~dpg.."
"%git%/bin/bash.exe" "%~dp0libraries.sh" || (pause & exit /b 1)
pause
