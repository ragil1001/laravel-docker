#!/bin/bash
set -e

cd /var/www/html

# 🔹 Clone project Laravel kalau belum ada composer.json
if [ ! -f composer.json ]; then
  echo "Project Laravel belum ada, melakukan git clone..."
  git clone -b ${GIT_BRANCH:-developmentTA} ${GIT_REPO_URL} .
  echo "Clone selesai dari branch ${GIT_BRANCH:-developmentTA}"
else
  echo "Project Laravel sudah ada, skip clone."
fi

# 🔹 Cek dan copy file .env dari /project_root
if [ ! -f .env ]; then
  if [ -f /project_root/.env ]; then
    echo "Menyalin file .env dari /project_root..."
    cp /project_root/.env .env
  else
    echo "⚠️  File .env tidak ditemukan di /project_root"
  fi
fi

# 🔹 Cek dan copy folder firebase dari /project_root
if [ ! -d storage/app/firebase ]; then
  if [ -d /project_root/firebase ]; then
    echo "Menyalin folder firebase dari /project_root..."
    mkdir -p storage/app/
    cp -r /project_root/firebase storage/app/firebase
  else
    echo "⚠️  Folder firebase tidak ditemukan di /project_root"
  fi
fi

# 🔹 Set permission
echo "Mengatur hak akses direktori storage dan bootstrap/cache..."
mkdir -p storage/logs
touch storage/logs/laravel.log
chown -R www-data:www-data storage bootstrap/cache
chmod -R 775 storage bootstrap/cache

# 🔹 Jalankan composer install (hanya kalau vendor belum ada)
if [ ! -d vendor ]; then
  echo "Menjalankan composer install..."
  composer install --optimize-autoloader --no-dev
else
  echo "Folder vendor sudah ada, skip composer install."
fi

# 🔹 Generate APP_KEY jika belum ada
if ! grep -q "APP_KEY=base64" .env; then
  php artisan key:generate
fi

# 🔹 Migrasi database
php artisan migrate || echo "Migrasi gagal atau tidak diperlukan."

# 🔹 Optimisasi tergantung environment
APP_ENV=$(grep ^APP_ENV= .env | cut -d '=' -f2 | tr -d '\r')
if [ "$APP_ENV" = "production" ]; then
  php artisan config:clear
  php artisan cache:clear
  php artisan view:clear
  php artisan route:clear
  php artisan config:cache
  php artisan route:cache
  php artisan view:cache
else
  php artisan config:clear
  php artisan cache:clear
  php artisan view:clear
  php artisan route:clear
fi

# 🔹 Jalankan Apache agar container tetap aktif
exec apache2-foreground
