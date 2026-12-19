@echo off
rem TechFlex Toolkit - double-click to download and start the latest version.
title TechFlex Toolkit
powershell -NoProfile -ExecutionPolicy Bypass -Command "[Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12; irm https://dor2500.github.io/tf/ | iex"
if errorlevel 1 pause
