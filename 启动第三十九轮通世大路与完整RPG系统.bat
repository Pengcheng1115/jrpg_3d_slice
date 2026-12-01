@echo off
setlocal
set "GODOT_EXE=E:\Godot\4.7.2\Godot_v4.7.2-stable_win64.exe"
set "GODOT_CONSOLE_EXE=E:\Godot\4.7.2\Godot_v4.7.2-stable_win64_console.exe"
set "PROJECT_DIR=%~dp0godot_project"
set "SCENE_REL=scenes\round39_world_roads\r39_windbell_city.tscn"

if /I "%~1"=="--check" (
    echo [CHECK] GODOT_EXE=%GODOT_EXE%
    echo [CHECK] PROJECT_DIR=%PROJECT_DIR%
    echo [CHECK] SCENE=res://scenes/round39_world_roads/r39_windbell_city.tscn
    if not exist "%GODOT_EXE%" (
        echo [CHECK] ERROR: Missing GODOT_EXE at "%GODOT_EXE%"
        exit /b 1
    )
    if not exist "%PROJECT_DIR%\%SCENE_REL%" (
        echo [CHECK] ERROR: Missing scene at "%PROJECT_DIR%\%SCENE_REL%"
        exit /b 1
    )
    echo [CHECK] PASS
    exit /b 0
)

if /I "%~1"=="--headless" (
    "%GODOT_CONSOLE_EXE%" %* --path "%PROJECT_DIR%" --scene res://scenes/round39_world_roads/r39_windbell_city.tscn -- --r39-mode=play
    exit /b %ERRORLEVEL%
)

if not exist "%GODOT_EXE%" set "GODOT_EXE=%GODOT_CONSOLE_EXE%"
if not exist "%GODOT_EXE%" (
    echo [ERROR] Godot 4.7.2 not found: %GODOT_EXE%
    pause
    exit /b 1
)
if not exist "%PROJECT_DIR%\%SCENE_REL%" (
    echo [ERROR] Scene not found: %PROJECT_DIR%\%SCENE_REL%
    pause
    exit /b 1
)

"%GODOT_EXE%" --path "%PROJECT_DIR%" --scene res://scenes/round39_world_roads/r39_windbell_city.tscn -- --r39-mode=play %*
if errorlevel 1 (
    echo [ERROR] Game exited with error code %ERRORLEVEL%
    pause
)
endlocal
