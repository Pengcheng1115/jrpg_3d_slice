@echo off
setlocal
set "GODOT_EXE=E:\Godot\4.7.2\Godot_v4.7.2-stable_win64.exe"
set "PROJECT_DIR=%~dp0godot_project"
set "SCENE_REL=scenes\round34_harbor_outskirts\r34_windbell_city.tscn"

if /I "%~1"=="--check" (
    echo [CHECK] GODOT_EXE=%GODOT_EXE%
    echo [CHECK] PROJECT_DIR=%PROJECT_DIR%
    echo [CHECK] SCENE=res://scenes/round34_harbor_outskirts/r34_windbell_city.tscn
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

"%GODOT_EXE%" --path "%PROJECT_DIR%" --scene res://scenes/round34_harbor_outskirts/r34_windbell_city.tscn -- --r34-mode=play %*
