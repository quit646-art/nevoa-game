@echo off
setlocal
cd /d "%~dp0"
set "GODOT="
echo Procurando o Godot 4.3...

rem Layout original: pasta Godot4 ao lado da pasta do projeto
call :try "%~dp0..\Godot4\Godot_v4.3-stable_win64.exe"
call :try "%~dp0Godot4\Godot_v4.3-stable_win64.exe"
call :try "%USERPROFILE%\Desktop\Godot4\Godot_v4.3-stable_win64.exe"
call :try "%USERPROFILE%\Documents\Godot4\Godot_v4.3-stable_win64.exe"
call :try "%USERPROFILE%\Downloads\Godot4\Godot_v4.3-stable_win64.exe"
call :try "C:\Godot4\Godot_v4.3-stable_win64.exe"

rem Busca rapida (so um nivel de pastas, sem varrer o PC inteiro)
call :search_shallow "%~dp0.."
call :search_shallow "%USERPROFILE%\Desktop"
call :search_shallow "%USERPROFILE%\Documents"
call :search_shallow "%USERPROFILE%\Downloads"

rem Se nao achou em nenhum lugar, baixa a versao portable oficial do
rem Godot 4.3 para dentro do proprio projeto (pasta Godot4). So na
rem primeira vez; depois ele ja fica aqui e abre direto.
if not defined GODOT (
    echo Godot nao encontrado neste PC.
    echo Baixando o Godot 4.3 portable oficial para dentro do projeto...
    echo Isso acontece so na primeira vez e pode demorar um pouco.
    powershell -NoProfile -ExecutionPolicy Bypass -Command "try { Invoke-WebRequest -Uri 'https://github.com/godotengine/godot/releases/download/4.3-stable/Godot_v4.3-stable_win64.exe.zip' -OutFile '%~dp0Godot4.zip'; Expand-Archive -LiteralPath '%~dp0Godot4.zip' -DestinationPath '%~dp0Godot4' -Force; Remove-Item -LiteralPath '%~dp0Godot4.zip' -Force } catch { exit 1 }"
    if exist "%~dp0Godot4\Godot_v4.3-stable_win64.exe" set "GODOT=%~dp0Godot4\Godot_v4.3-stable_win64.exe"
)

if not defined GODOT (
    echo.
    echo Nao consegui baixar o Godot 4.3 portable. Verifique sua internet.
    echo.
    echo Opcao 1: coloque a pasta do projeto ao lado da pasta Godot4,
    echo          ou seja, as duas dentro da mesma pasta, e tente de novo.
    echo Opcao 2: abra o Godot manualmente, clique em Importar e
    echo          selecione o arquivo project.godot desta pasta.
    echo.
    pause
    exit /b 1
)

echo Encontrei: "%GODOT%"

rem Projeto baixado do GitHub nao traz a pasta .godot (cache de importacao).
rem Sem importar uma vez, o jogo abre numa tela cinza vazia.
if not exist "%~dp0.godot\global_script_class_cache.cfg" (
    echo Primeira vez neste PC: importando os arquivos do jogo...
    echo Isso pode demorar um pouco, nao feche esta janela.
    echo Nas proximas vezes, nesta mesma pasta, abre direto e rapido.
    start /wait "" "%GODOT%" --headless --import --path "%~dp0."
    echo Importacao concluida.
)

echo Abrindo o jogo...
start "" "%GODOT%" --path "%~dp0."
exit /b 0

:try
if not defined GODOT if exist "%~1" set "GODOT=%~1"
goto :eof

:search_shallow
if defined GODOT goto :eof
if not exist "%~1" goto :eof
for /f "delims=" %%D in ('dir /b /ad "%~1\Godot*" 2^>nul') do call :try "%~1\%%D\Godot_v4.3-stable_win64.exe"
for /f "delims=" %%D in ('dir /b /ad "%~1" 2^>nul') do call :try "%~1\%%D\Godot4\Godot_v4.3-stable_win64.exe"
goto :eof
