#!/bin/bash

# Exit immediately if a command exits with a non-zero status
set -e

echo "======================================================"
echo "          TestPlanIt Platform Auto-Updater"
echo "======================================================"
echo

# Step 1: Optional Backup
read -p "Do you want to create a backup before updating? (y/n) [y]: " BACKUP_CONFIRM
BACKUP_CONFIRM=${BACKUP_CONFIRM:-y}

if [[ "$BACKUP_CONFIRM" =~ ^[Yy]$ ]]; then
    echo
    echo "Launching backup..."
    if [ -f "./backup.sh" ]; then
        chmod +x ./backup.sh
        ./backup.sh
    else
        echo "Error: backup.sh script not found!"
        exit 1
    fi
fi

echo
echo "[1/3] Pulling the latest Docker images..."
docker compose pull

echo
echo "[2/3] Restarting containers with updated images..."
docker compose up -d

echo
echo "[3/3] Cleaning up old dangling Docker images..."
docker image prune -f

echo
echo "======================================================"
echo "Update successfully completed!"
echo "The platform is starting up. Please check the logs if needed:"
echo "  docker compose logs -f app"
echo
echo "You can access TestPlanIt at: http://localhost:3300"
echo "======================================================"
