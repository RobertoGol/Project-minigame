@echo off
rem Быстрый запуск на ПК (Windows). Укажите путь к Godot 4.7.2, если он другой.
set GODOT="%ProgramFiles%\Godot\Godot_v4.7.2-stable_win64.exe"
if not exist %GODOT% set GODOT="K:\Godot\Godot_v4.7.2-stable_win64.exe"
%GODOT% --path "%~dp0" %*
