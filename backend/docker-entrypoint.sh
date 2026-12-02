#!/bin/sh
set -eu

PORT_VALUE="${PORT:-10000}"
case "$PORT_VALUE" in
  ''|*[!0-9]*) echo "Invalid PORT value" >&2; exit 1 ;;
esac

# Update Apache's listen and virtual-host ports for Render.
sed -ri "s/^Listen 80$/Listen ${PORT_VALUE}/" /etc/apache2/ports.conf
sed -ri "s/<VirtualHost \\*:80>/<VirtualHost *:${PORT_VALUE}>/" /etc/apache2/sites-available/000-default.conf

exec "$@"
