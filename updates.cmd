@echo off

REM NAME: Windows Update Loop Fix
REM VERSION: 5.0
REM BUILD DATE: 17 December 2019
REM AUTHOR: aakkam22

REM Function to elevate privileges
:checkAdmin
fsutil dirty query %systemdrive% >nul
	if '%errorlevel%' NEQ '0' (
		echo Requesting administrative privileges...
		goto uacPrompt
	) else ( goto gotAdmin )

:uacPrompt
echo Set UAC = CreateObject^("Shell.Application"^) > "%temp%\getadmin.vbs"
set params = %*:"=""
echo UAC.ShellExecute "cmd.exe", "/c %~s0 %params%", "", "runas", 1 >> "%temp%\getadmin.vbs"

"%temp%\getadmin.vbs"
del "%temp%\getadmin.vbs"
exit /B

:gotAdmin
pushd "%CD%"
CD /D "%~dp0"

call :setWindow
goto determineArc

REM Function to set the window properties
:setWindow
title Windows Update Loop Fix
mode con cols=80 lines=40
goto :eof

REM Function to print header
:printHeader
cls
echo.
echo %screen%
echo.
goto :eof

REM determine whether the system is 32 or 64-bit
:determineArc
reg Query "HKLM\Hardware\Description\System\CentralProcessor\0" | find /i "x86" > NUL && set arc=32BIT || set arc=64BIT >nul 2>&1

:: BEGIN blocksaffinity: verify packages, detect installed updates, and apply prerequisites safely
	if %arc%==32BIT set cabArch=x86
	if %arc%==64BIT set cabArch=x64

REM Verify downloaded packages before changing the system.
for %%F in (3020369.msu 3172605.msu wua.exe) do if not exist "%systemdrive%\packages\%%F" goto packageMissing
for %%F in (3020369.msu 3172605.msu) do if %%~zF LSS 100000 goto packageInvalid
for %%F in (4490628.msu 4474419.msu) do if not exist "%systemdrive%\packages\%%F" goto packageMissing
for %%F in (4490628.msu) do if %%~zF LSS 1000000 goto packageInvalid
for %%F in (4474419.msu) do if %%~zF LSS 10000000 goto packageInvalid

REM Stage 3 prerequisites: servicing stack first, then SHA-2 support.
call :isInstalled 4490628
if errorlevel 1 (
	echo Installing prerequisite KB4490628...
	call :installMsu "%systemdrive%\packages\4490628.msu" KB4490628
	if errorlevel 1 goto installError
	call :scheduleResume
	if errorlevel 1 goto installError
	shutdown -r -t 0
	exit /b
)
call :isInstalled 4474419
if errorlevel 1 (
	echo Installing prerequisite KB4474419...
	call :installMsu "%systemdrive%\packages\4474419.msu" KB4474419
	if errorlevel 1 goto installError
	call :scheduleResume
	if errorlevel 1 goto installError
	shutdown -r -t 0
	exit /b
)

call :isInstalled 3020369
if errorlevel 1 (
	call :installMsu "%systemdrive%\packages\3020369.msu" KB3020369
	if errorlevel 1 goto installError
)
call :isInstalled 3172605
if errorlevel 1 (
	call :installMsu "%systemdrive%\packages\3172605.msu" KB3172605
	if errorlevel 1 goto installError
)
goto restart

:isInstalled
wmic qfe get HotFixID 2>nul | findstr /i /c:"KB%~1" >nul
if not errorlevel 1 exit /b 0
exit /b 1

:installMsu
if not exist "%~1" exit /b 2
wusa.exe "%~1" /quiet /norestart
set installCode=%errorlevel%
if "%installCode%"=="0" exit /b 0
if "%installCode%"=="3010" exit /b 0
if "%installCode%"=="2359302" exit /b 0
echo %~2 failed with Windows Update Standalone Installer exit code %installCode%.
exit /b 1

:scheduleResume
reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\RunOnce" /v updatesinstall /t REG_SZ /d "\"%systemdrive%\packages\updates.cmd\"" /f >nul
if errorlevel 1 (echo Could not schedule stage 3 to resume after restart.& exit /b 1)
exit /b 0

:packageMissing
echo A required downloaded package is missing from %systemdrive%\packages.
goto fatal
:packageInvalid
echo A downloaded update package is unexpectedly small; refusing to install it.
goto fatal
:installError
echo Stage 3 stopped because an update installation failed. See %systemdrive%\install.log and the message above.
goto fatal
:fatal
echo No further changes will be made. Press any key to exit.
pause>nul
exit /b 1
:: END blocksaffinity: verify packages, detect installed updates, and apply prerequisites safely

:updateHeader
set screen=Stage 3 of 3 (Installing Updates)
call :printHeader
echo Please wait while the updates are installed.
echo.
goto :eof

REM Original per-architecture install routines retained for reference.
:firstInstall32
call :updateHeader
echo Installing KB3020369...
timeout /t 5 /nobreak>nul
REM check if previous directory exists and remove it
rmdir %systemdrive%\packages\3020369 /s /q >nul 2>&1 
md %systemdrive%\packages\3020369
expand -f:* "%systemdrive%\packages\3020369.msu" "%systemdrive%\packages\3020369" >nul 2>&1

dism.exe /online /add-package /packagepath:"%systemdrive%\packages\3020369\Windows6.1-KB3020369-x86.cab" /norestart /logpath:"%systemdrive%\install.log"
timeout /t 5 /nobreak>nul
goto secondInstall32

REM kb3172605 installation for 32-bit systems
:secondInstall32
call :updateHeader
echo Installing KB3172605...
REM check if previous directory exists and remove it
rmdir %systemdrive%\packages\3172605 /s /q >nul 2>&1
md %systemdrive%\packages\3172605
expand -f:* "%systemdrive%\packages\3172605.msu" "%systemdrive%\packages\3172605" >nul 2>&1

dism.exe /online /add-package /packagepath:"%systemdrive%\packages\3172605\Windows6.1-KB3172605-x86.cab" /norestart /logpath:"%systemdrive%\install.log"
echo.
timeout /t 7
goto restart

REM kb3020369 installation for 64-bit systems
:firstInstall64
call :updateHeader
echo Installing KB3020369...
timeout /t 5 /nobreak>nul
REM check if previous directory exists and remove it
rmdir %systemdrive%\packages\3020369 /s /q >nul 2>&1 
md %systemdrive%\packages\3020369
expand -f:* "%systemdrive%\packages\3020369.msu" "%systemdrive%\packages\3020369" >nul 2>&1

dism.exe /online /add-package /packagepath:"%systemdrive%\packages\3020369\Windows6.1-KB3020369-x64.cab" /norestart /logpath:"%systemdrive%\install.log"
timeout /t 5 /nobreak>nul
goto secondInstall64

REM kb3172605 installation for 64-bit systems
:secondInstall64
call :updateHeader
echo Installing KB3172605...
REM check if previous directory exists and remove it
rmdir %systemdrive%\packages\3172605 /s /q >nul 2>&1
md %systemdrive%\packages\3172605
expand -f:* "%systemdrive%\packages\3172605.msu" "%systemdrive%\packages\3172605" >nul 2>&1

dism.exe /online /add-package /packagepath:"%systemdrive%\packages\3172605\Windows6.1-KB3172605-x64.cab" /norestart /logpath:"%systemdrive%\install.log"
echo.
timeout /t 7
goto restart

REM set the RunOnce registry key to execute the cleanup.cmd script, then restart the computer
:restart
set screen=Restart Computer
call :printHeader
echo Your computer needs to restart to continue. 
echo The script will continue after you log back on.
echo.
timeout /t 7
reg add HKCU\Software\Microsoft\Windows\CurrentVersion\RunOnce /v updatesinstall /t REG_EXPAND_SZ /d %systemdrive%\packages\cleanup.cmd >nul 2>&1
shutdown -r -t 0
