@echo off
setlocal enabledelayedexpansion

echo ======================================================
echo          TestPlanIt Platform Auto-Updater
echo ======================================================
echo.

:: Step 1: Optional Backup
set /p BACKUP_CONFIRM="Do you want to create a backup before updating? (y/n) [y]: "
if "%BACKUP_CONFIRM%"=="" set BACKUP_CONFIRM=y

if /i "%BACKUP_CONFIRM%"=="y" (
    echo.
    echo Launching backup...
    call backup.bat
    if %ERRORLEVEL% neq 0 (
        echo.
        echo [WARNING] Backup failed or was cancelled. 
        set /p PROCEED_CONFIRM="Do you still want to proceed with the update? (y/n) [n]: "
        if /i "!PROCEED_CONFIRM!" neq "y" (
            echo Update cancelled by user.
            pause
            exit /b 1
        )
    )
)

echo.
echo [1/3] Pulling the latest Docker images...
docker compose pull
if %ERRORLEVEL% neq 0 (
    echo Error: Failed to pull latest images. Please check your internet connection or Docker daemon.
    goto error
)

echo.
echo [2/3] Restarting containers with updated images...
docker compose up -d
if %ERRORLEVEL% neq 0 (
    echo Error: Failed to recreate and start containers.
    goto error
)

echo.
echo [3/3] Cleaning up old dangling Docker images...
docker image prune -f

echo.
echo ======================================================
echo Update successfully completed!
echo The platform is starting up. Please check the logs if needed:
echo   docker compose logs -f app
echo.
echo You can access TestPlanIt at: http://localhost:3300
echo ======================================================
pause
exit /b 0

:error
echo.
echo ======================================================
echo Update FAILED! Please check the output above.
echo ======================================================
pause
exit /b 1
