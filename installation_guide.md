# Инструкция по установке TestPlanIt через Docker

В данном руководстве описан процесс развертывания платформы **TestPlanIt** с использованием Docker. Руководство разделено на две части: локальная установка для разработки/тестирования и установка на внешний (продуктовый) сервер с обеспечением безопасности.

---

## 1. Локальная установка (Local Development/Testing)

Локальная установка ориентирована на быстрый запуск на персональном компьютере под управлением Windows, macOS или Linux.

### Требования

- **Docker Desktop** (с поддержкой WSL 2 на Windows) или **Docker Engine** с **Docker Compose**.
- Достаточно ресурсов (рекомендуется выделить Docker минимум 4 ГБ ОЗУ, так как Elasticsearch и СУБД требовательны к памяти).

### Пошаговый запуск

#### Шаг 1: Подготовка файлов

Создайте рабочую директорию и поместите туда два файла: `docker-compose.yml` и `.env`.

> [!TIP]
> Убедитесь, что в начале вашего `docker-compose.yml` нет устаревшей строки `version: '3.8'`, чтобы избежать предупреждений в терминале.

#### Шаг 2: Настройка переменных окружения (`.env`)

Для локального запуска можно использовать стандартные параметры. Убедитесь, что переменные указаны корректно.

Пример локального `.env` файла:

```ini
# Общие настройки приложения
NODE_ENV=production
NEXTAUTH_SECRET=generate_a_random_string_here
APP_URL=http://localhost:3000
NEXTAUTH_URL=http://localhost:3000

# Первичные данные администратора
ADMIN_EMAIL=admin@testplanit.local
ADMIN_NAME=Administrator
ADMIN_PASSWORD=YourSecurePassword123

# Настройки PostgreSQL
POSTGRES_USER=testplanit_user
POSTGRES_PASSWORD=postgres_secure_pass
POSTGRES_DB=testplanit_prod
DATABASE_URL=postgresql://testplanit_user:postgres_secure_pass@db:5432/testplanit_prod

# Настройки Valkey (очереди задач)
VALKEY_URL=redis://redis:6379

# Настройки Elasticsearch (поиск)
ELASTICSEARCH_NODE=http://elasticsearch:9200

# Локальное S3-хранилище (MinIO)
STORAGE_PROVIDER=s3
S3_ENDPOINT=http://minio:9000
S3_PUBLIC_URL=http://localhost:9000
S3_ACCESS_KEY=minio_admin_user
S3_SECRET_KEY=minio_admin_password
S3_BUCKET=testplanit-artifacts
S3_REGION=us-east-1
S3_FORCE_PATH_STYLE=true

# Дублирующие переменные AWS S3 для поддержки работы API генерации signed URL
AWS_REGION=us-east-1
AWS_DEFAULT_REGION=us-east-1
AWS_ACCESS_KEY_ID=minio_admin_user
AWS_SECRET_ACCESS_KEY=minio_admin_password
AWS_BUCKET_NAME=testplanit-artifacts
AWS_ENDPOINT_URL=http://minio:9000
AWS_PUBLIC_ENDPOINT_URL=http://localhost:9000

# Ключ шифрования данных (обязательно 32-байтный hex-ключ, 64 символа)
ENCRYPTION_KEY=64f7b3a9c1e2d3f4a5b6c7d8e9f0a1b2c3d4e5f6a7b8c9d0e1f2a3b4c5d6e7f8
```

#### Шаг 3: Запуск контейнеров

Откройте терминал (PowerShell или Bash) в папке с проектом и запустите службы в фоновом режиме:

```bash
docker compose up -d
```

Службы будут скачаны и запущены. Дождитесь статуса `healthy` для баз данных (это можно проверить через `docker ps`).

#### Шаг 4: Инициализация базы данных (Сидинг)

Поскольку контейнер по умолчанию не запускает наполнение базы данных начальными системными настройками и учетной записью администратора, **необходимо выполнить сидинг вручную**:

```bash
docker compose exec app npx tsx prisma/seed.ts
```

_Данная команда создаст роли, разрешения, шаблонные поля и учетную запись администратора, указанную в вашем `.env` в полях `ADMIN_EMAIL` и `ADMIN_PASSWORD`._

#### Шаг 5: Проверка работоспособности

Откройте браузер по адресу: [http://localhost:3000](http://localhost:3000) и войдите под администратором.

---

## 2. Установка на внешний (Production) сервер

Развертывание на внешнем сервере требует дополнительной настройки сетевой безопасности, защиты данных, использования SSL-сертификатов и правильного ограничения портов.

### Отличия от локальной установки

| Параметр / Характеристика   | Локально                                   | Внешний сервер (Production)                                                    |
| :-------------------------- | :----------------------------------------- | :----------------------------------------------------------------------------- |
| **Протокол**                | `http://`                                  | `https://` (обязательно для безопасности сессий)                               |
| **Порты служб**             | Допускается проброс портов БД/MinIO наружу | Открыт только порт reverse-proxy (80/443), порты БД/MinIO закрыты брандмауэром |
| **Секреты (`.env`)**        | Статические/простые                        | Уникальные сгенерированные криптографические ключи                             |
| **Сбор логов и мониторинг** | В консоль Docker                           | Направление в файлы или специализированные системы сбора логов                 |
| **Резервное копирование**   | Не требуется                               | Ежедневные бэкапы томов базы данных и S3 хранилища                             |

---

### Пошаговый процесс развертывания на сервере

#### Шаг 1: Подготовка сервера и брандмауэра

1. Установите Docker и Docker Compose на чистый сервер (например, Ubuntu Server).
2. Настройте брандмауэр (UFW). Должен быть открыт доступ только к портам:
   - `22` (SSH)
   - `80` (HTTP — для редиректа и валидации Let's Encrypt)
   - `443` (HTTPS)

   Порты PostgreSQL (`5432`), MinIO (`9000`, `9001`), Elasticsearch (`9200`) и Valkey (`6379`) **не должны быть опубликованы наружу**.

#### Шаг 2: Генерация уникальных ключей и секретов

На продакшене нельзя использовать дефолтные или простые ключи. Сгенерируйте их с помощью OpenSSL в терминале сервера:

1. **Генерация `NEXTAUTH_SECRET`** (случайная строка):
   ```bash
   openssl rand -base64 32
   ```
2. **Генерация `ENCRYPTION_KEY`** (32-байтный hex-ключ, ровно 64 символа):
   ```bash
   openssl rand -hex 32
   ```

#### Шаг 3: Настройка `.env` файла на сервере

Примените сгенерированные ключи и укажите доменное имя:

```ini
NODE_ENV=production
APP_URL=https://testplanit.yourdomain.com
NEXTAUTH_URL=https://testplanit.yourdomain.com
NEXTAUTH_SECRET=РЕЗУЛЬТАТ_ГЕНЕРАЦИИ_BASE64
ENCRYPTION_KEY=РЕЗУЛЬТАТ_ГЕНЕРАЦИИ_HEX

# Учетные записи СУБД и MinIO сделайте максимально сложными
POSTGRES_PASSWORD=сложный_пароль_бд
S3_SECRET_KEY=сложный_пароль_minio

# Обязательно укажите соответствующие дубликаты AWS_* для работы API генерации signed URL
AWS_ACCESS_KEY_ID=имя_пользователя_minio
AWS_SECRET_ACCESS_KEY=сложный_пароль_minio
AWS_BUCKET_NAME=testplanit-artifacts
AWS_ENDPOINT_URL=http://minio:9000
AWS_PUBLIC_ENDPOINT_URL=https://minio.yourdomain.com
```

#### Шаг 4: Закрытие портов в `docker-compose.yml`

Убедитесь, что в `docker-compose.yml` секция `ports` прописана **только** для веб-сервера (прокси) и, при необходимости, для основного приложения, но привязана к локальному хосту (`127.0.0.1:3000:3000`), чтобы исключить прямой доступ из интернета.

Пример безопасной секции портов основного приложения:

```yaml
ports:
  - "127.0.0.1:3000:3000"
```

#### Шаг 5: Настройка Reverse Proxy (Nginx / Caddy / Traefik) и SSL

Для работы авторизации по HTTPS перед приложением устанавливается прокси-сервер.

##### Пример конфигурации Nginx (с SSL-сертификатом от Certbot/Let's Encrypt):

```nginx
server {
    listen 80;
    server_name testplanit.yourdomain.com;
    return 301 https://$host$request_uri;
}

server {
    listen 443 ssl;
    server_name testplanit.yourdomain.com;

    ssl_certificate /etc/letsencrypt/live/testplanit.yourdomain.com/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/testplanit.yourdomain.com/privkey.pem;

    client_max_body_size 50M; # Важно для загрузки тяжелых артефактов/скриншотов

    location / {
        proxy_pass http://127.0.0.1:3000;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection 'upgrade';
        proxy_set_header Host $host;
        proxy_cache_bypass $http_upgrade;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded-for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }
}
```

#### Шаг 6: Сборка и первый запуск на сервере

Запустите Docker Compose:

```bash
docker compose up -d
```

Выполните миграции и ручной запуск сидинга базы данных:

```bash
docker compose exec app npx tsx prisma/seed.ts
```

#### Шаг 7: Автоматизация резервного копирования

Создайте регулярную задачу (cron) для резервного копирования данных СУБД.
Пример скрипта бэкапа:

```bash
#!/bin/bash
BACKUP_DIR="/opt/testplanit/backups"
TIMESTAMP=$(date +"%Y%m%d_%H%M%S")
docker compose exec -t db pg_dump -U testplanit_user testplanit_prod | gzip > "$BACKUP_DIR/db_backup_$TIMESTAMP.sql.gz"
# Хранить бэкапы последние 14 дней
find "$BACKUP_DIR" -type f -mtime +14 -name "*.sql.gz" -delete
```

Установите запуск этого скрипта через `crontab -e` каждую ночь.

---

## 3. Обновление платформы и очистка диска

Для обновления TestPlanIt до последней версии и удаления старых неиспользуемых образов выполните следующие шаги:

### Шаг 1: Загрузка обновлений
Загрузите актуальные версии образов, прописанных в `docker-compose.yml`:
```bash
docker compose pull
```

### Шаг 2: Перезапуск контейнеров
Примените обновления, перезапустив контейнеры в фоновом режиме:
```bash
docker compose up -d
```
Docker автоматически пересоздаст только те контейнеры, для которых появились новые версии образов.

### Шаг 3: Очистка диска от старых образов
После обновления старые версии образов остаются в системе без тегов (они отображаются как `<none>`). Чтобы освободить дисковое пространство, запустите команду удаления неиспользуемых образов:
```bash
docker image prune -f
```

> [!TIP]
> Если образ `<none>` не удаляется, так как на него ссылается остановленный контейнер (например, старая копия приложения), выполните очистку неиспользуемых контейнеров, а затем повторите очистку образов:
> ```bash
> docker container prune -f
> docker image prune -f
> ```

