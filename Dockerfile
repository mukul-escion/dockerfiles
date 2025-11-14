# Simple WordPress Dockerfile
FROM wordpress:latest

# Install additional PHP extensions commonly needed
RUN docker-php-ext-install exif

# Install WP-CLI

# Install dependencies for wp-cli
RUN apt-get update && apt-get install -y \
    mariadb-client less vim wget unzip git curl \
    && rm -rf /var/lib/apt/lists/*

# Install wp-cli
RUN curl -O https://raw.githubusercontent.com/wp-cli/builds/gh-pages/phar/wp-cli.phar \
    && chmod +x wp-cli.phar \
    && mv wp-cli.phar /usr/local/bin/wp


# Set proper permissions
RUN chown -R www-data:www-data /var/www/html

# Create uploads directory
RUN mkdir -p /var/www/html/wp-content/uploads \
    && chown -R www-data:www-data /var/www/html/wp-content/uploads

# Default WordPress port
EXPOSE 80

# Use default WordPress entrypoint
CMD ["apache2-foreground"]