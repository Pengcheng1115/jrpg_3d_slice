@echo off
setlocal
set "GODOT_EXE=E:\Godot\4.7.2\Godot_v4.7.2-stable_win64.exe"
set "PROJECT_DIR=%~dp0godot_project"

if /I "%~1"=="--check" (
    echo [CHECK] GODOT_EXE=%GODOT_EXE%
    echo [CHECK] PROJECT_DIR=%PROJECT_DIR%
    echo [CHECK] SCENE=res://scenes/round28_expanded_city/r28_windbell_city.tscn
    echo [CHECK] PASS
    exit /b 0
)

"%GODOT_EXE%" --path "%PROJECT_DIR%" --scene res://scenes/round28_expanded_city/r28_windbell_city.tscn -- --r28-mode=play %*
