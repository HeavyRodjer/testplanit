@echo off
setlocal enabledelayedexpansion

:: Get current timestamp for folder name (format: YYYYMMDD_HHMMSS)
for /f "tokens=2 delims==" %%I in ('wmic os get localdatetime /value') do set datetime=%%I
set TIMESTAMP=%datetime:~0,8%_%datetime:~8,6%
set BACKUP_DIR=backup_%TIMESTAMP%

echo Creating backup directory: %BACKUP_DIR%
mkdir %BACKUP_DIR%

echo [1/3] Dumping PostgreSQL database...
docker compose exec db sh -c "pg_dump -U testplanit_user testplanit_prod > /tmp/backup_db.sql"
if %ERRORLEVEL% neq 0 (
    echo Error: Failed to dump database inside the container.
    goto error
)

docker cp testplanit_db:/tmp/backup_db.sql %BACKUP_DIR%/backup_db.sql
if %ERRORLEVEL% neq 0 (
    echo Error: Failed to copy database dump to host.
    goto error
)

docker compose exec db rm /tmp/backup_db.sql

echo [2/3] Archiving MinIO storage...
docker cp testplanit_storage:/data %BACKUP_DIR%\miniodata_temp
if %ERRORLEVEL% neq 0 (
    echo Error: Failed to copy MinIO data from container.
    goto error
)

tar -czf %BACKUP_DIR%\miniodata.tar.gz -C %BACKUP_DIR%\miniodata_temp .
if %ERRORLEVEL% neq 0 (
    echo Error: Failed to archive MinIO data on host.
    rmdir /s /q %BACKUP_DIR%\miniodata_temp
    goto error
)

rmdir /s /q %BACKUP_DIR%\miniodata_temp

echo [3/3] Copying configuration files...
copy .env %BACKUP_DIR%\.env
copy docker-compose.yml %BACKUP_DIR%\docker-compose.yml

echo.
echo ======================================================
echo Backup successfully completed!
echo Backup files are stored in: %BACKUP_DIR%
echo ======================================================
pause
exit /b 0

:error
echo.
echo ======================================================
echo Backup FAILED! Please verify that Docker is running.
echo ======================================================
pause
exit /b 1
