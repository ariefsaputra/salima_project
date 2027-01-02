#!/bin/bash
# Memasang backend di hosting cPanel. Dijalankan oleh .cpanel.yml lewat tombol
# "Deploy HEAD Commit" di Git Version Control. Aman diulang.
set -euo pipefail

APP="$(cd "$(dirname "$0")/.." && pwd)"
DOCROOT="${SALIMA_DOCROOT:-$HOME/public_html/salima_project}"
cd "$APP"

# PHP baris perintah bawaan hosting bisa lebih lama daripada PHP web.
PHP="${SALIMA_PHP:-}"
for candidate in /opt/alt/php85/usr/bin/php /opt/cpanel/ea-php85/root/usr/bin/php \
    /opt/alt/php84/usr/bin/php /opt/cpanel/ea-php84/root/usr/bin/php; do
    [ -z "$PHP" ] && [ -x "$candidate" ] && PHP="$candidate"
done
[ -n "$PHP" ] || { echo "GAGAL: PHP 8.4 atau 8.5 tidak ditemukan."; exit 1; }
"$PHP" -v | head -1

COMPOSER="${SALIMA_COMPOSER:-$HOME/.local/composer-2.10.2.phar}"
if [ ! -f "$COMPOSER" ]; then
    mkdir -p "$(dirname "$COMPOSER")"
    curl -fsSL -o "$COMPOSER.tmp" https://github.com/composer/composer/releases/download/2.10.2/composer.phar
    echo "5ee7125f8a30a34d246cefdc0bc85b8a783b28f2aec968994118512350d28027  $COMPOSER.tmp" | sha256sum -c -
    mv "$COMPOSER.tmp" "$COMPOSER"
fi
# --no-scripts karena hosting menonaktifkan proc_open, yang dipakai Composer
# untuk menjalankan skrip. package:discover dijalankan langsung di bawah.
COMPOSER_MEMORY_LIMIT=-1 "$PHP" "$COMPOSER" install \
    --no-dev --prefer-dist --optimize-autoloader --no-interaction --no-progress --no-scripts

if [ ! -f .env ]; then
    (umask 077 && cp deploy/env.production .env)
    "$PHP" artisan key:generate --force
fi
chmod 600 .env
"$PHP" artisan config:clear
"$PHP" artisan package:discover

for key in DB_PASSWORD QF_CLIENT_ID QF_CLIENT_SECRET; do
    if grep -qE "^$key=(\"\")?[[:space:]]*$" .env; then
        echo "BELUM SELESAI: isi $key di $APP/.env, lalu jalankan deploy lagi."
        exit 0
    fi
done

"$PHP" artisan migrate --force
"$PHP" artisan optimize

# Hanya isi public/ yang boleh dibuka dari web. index.php dan .htaccess dari
# hosting (pengaturan versi PHP) dipertahankan, jadi folder ini disalin.
mkdir -p "$DOCROOT"
rm -rf "$DOCROOT/build"
cp -R public/build public/robots.txt public/favicon.ico "$DOCROOT/"
printf "<?php\n\nrequire '%s/public/index.php';\n" "$APP" > "$DOCROOT/index.php"
grep -qs 'RewriteRule ^ index.php' "$DOCROOT/.htaccess" \
    || { echo; cat public/.htaccess; } >> "$DOCROOT/.htaccess"

# Diambil ulang hanya jika daftar terjemahan di config/services.php berubah.
"$PHP" artisan quran:search-sync --if-outdated

# Susunan kata berasal dari berkas di repo, jadi tidak memerlukan jaringan.
"$PHP" artisan quran:words-import --if-missing

# Teks dan arti untuk daftar kata seakar. Tanpa data ini daftarnya tetap tampil
# dengan surah dan ayatnya saja, jadi kegagalannya tidak menghentikan pemasangan.
"$PHP" artisan quran:word-texts-sync --if-missing \
    || echo "PERHATIAN: arti kata seakar belum lengkap. Jalankan deploy lagi."

# Data ini jarang berubah. Hapus penandanya untuk mengambil ulang.
if [ ! -f storage/app/quran-synced ]; then
    "$PHP" artisan quran:mushaf-sync
    touch storage/app/quran-synced
fi

if ! grep -qE "^SALIMA_CONTACT_EMAIL=.*@" .env; then
    echo "PERHATIAN: /privasi dan /ketentuan belum tampil. Isi SALIMA_CONTACT_EMAIL di $APP/.env, lalu jalankan deploy lagi."
fi

echo "SELESAI: backend Salima terpasang."
