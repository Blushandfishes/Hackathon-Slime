@echo off
setlocal
if defined GODOT_EXE (
    start "" "%GODOT_EXE%" --editor --path "%~dp0." res://scenes/levels/whitebox_test1.tscn
    exit /b
)
where godot >nul 2>nul
if errorlevel 1 (
    echo Import project.godot in Godot 4.7.2, or set GODOT_EXE to your Godot executable.
    pause
    exit /b 1
)
start "" godot --editor --path "%~dp0." res://scenes/levels/whitebox_test1.tscn
