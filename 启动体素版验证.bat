@echo off
chcp 65001 >nul
setlocal
set "GODOT_EXE=E:\Godot\4.7.2\Godot_v4.7.2-stable_win64.exe"
if not exist "%GODOT_EXE%" (
    echo [ERROR] Godot 4.7.2 not found at %GODOT_EXE%
    pause
    exit /b 1
)
if /i "%~1"=="--check" (
    echo BAT_OK GODOT_EXE=%GODOT_EXE% SCENE=res://scenes/voxel_r11/morningwind_plaza_voxel.tscn
    exit /b 0
)
start "" "%GODOT_EXE%" --path "%~dp0godot_project" --scene res://scenes/voxel_r11/morningwind_plaza_voxel.tscn %*
endlocal
