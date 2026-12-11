@echo off
setlocal
cd /d "%~dp0"
set "GODOT="

rem 1) Layout original: pasta Godot4 ao lado da pasta do projeto
call :try "%~dp0..\Godot4\Godot_v4.3-stable_win64.exe"
call :try "%~dp0Godot4\Godot_v4.3-stable_win64.exe"
call :try "%USERPROFILE%\Desktop\Godot4\Godot_v4.3-stable_win64.exe"
call :try "%USERPROFILE%\Documents\Godot4\Godot_v4.3-stable_win64.exe"
call :try "%USERPROFILE%\Downloads\Godot4\Godot_v4.3-stable_win64.exe"
call :try "C:\Godot4\Godot_v4.3-stable_win64.exe"

rem 2) Procura em subpastas dos locais mais comuns
call :search "%USERPROFILE%\Desktop"
call :search "%USERPROFILE%\Documents"
call :search "%USERPROFILE%\Downloads"

if not defined GODOT (
    echo.
    echo Nao encontrei o Godot 4.3 neste PC.
    echo.
    echo Opcao 1: coloque a pasta do projeto ao lado da pasta Godot4,
    echo          ou seja, as duas dentro da mesma pasta, e tente de novo.
    echo Opcao 2: abra o Godot manualmente, clique em Importar e
    echo          selecione o arquivo project.godot desta pasta.
    echo.
    pause
    exit /b 1
)

start "" "%GODOT%" --editor --path "%~dp0."
exit /b 0

:try
if not defined GODOT if exist "%~1" set "GODOT=%~1"
goto :eof

:search
if defined GODOT goto :eof
if not exist "%~1" goto :eof
for /f "delims=" %%F in ('dir /s /b "%~1\Godot_v4.3-stable_win64.exe" 2^>nul') do if not defined GODOT set "GODOT=%%F"
goto :eof
