@echo off
title Instalando Ultron
echo Instalando Ultron... no cierres esta ventana.
echo.
powershell -NoProfile -ExecutionPolicy Bypass -NoExit -Command "irm https://raw.githubusercontent.com/jorgeluisplazajimenez77-rgb/OpenUltron/instalador/instalar-ultron.ps1 | iex"
