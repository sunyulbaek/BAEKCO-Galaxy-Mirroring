@echo off
chcp 65001 >nul
title BAEKCO Galaxy Mirroring - Install
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Install.ps1"
