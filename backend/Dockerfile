FROM php:8.3-apache

# The proxy requires PHP cURL for secure upstream requests.
RUN apt-get update \
    && apt-get install -y --no-install-recommends libcurl4-openssl-dev \
    && docker-php-ext-install curl \
    && rm -rf /var/lib/apt/lists/* \
    && a2enmod headers

ENV PORT=10000

# Run Apache on Render's injected PORT (10000 by default).
COPY docker-entrypoint.sh /usr/local/bin/dfish-entrypoint
RUN chmod +x /usr/local/bin/dfish-entrypoint

COPY cloudwave-proxy.php /var/www/html/index.php
COPY healthz /var/www/html/healthz

RUN chown -R www-data:www-data /var/www/html \
    && find /var/www/html -type f -exec chmod 0644 {} \;

EXPOSE 10000
ENTRYPOINT ["/usr/local/bin/dfish-entrypoint"]
CMD ["apache2-foreground"]
