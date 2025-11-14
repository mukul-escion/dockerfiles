#!/bin/bash

# Setup script for local-playground-testing-wordpress (wordpress)
# Project: playground-testing
# Environment: local

echo "Setting up local-playground-testing-wordpress service..."

# Set proper permissions for WordPress (files in /srv/docker/)
  
    PROJECT_PATH="/srv/docker/projects/playground-testing/local/local-playground-testing-wordpress"
DOCKER_PATH="/opt/projects/playground-testing/local/local-playground-testing-wordpress"
ZIP_FILE="$PROJECT_PATH/wp-content.zip"
SQL_FILE_GZ="$PROJECT_PATH/dB.sql.gz"
CONTAINER=$(docker compose ps -q local-playground-testing-wordpress)





if [ ! -f "$ZIP_FILE" ]; then
    echo "⚠️  wp-content.zip not found: $ZIP_FILE"
    echo "   → wp-content replacement will be skipped"
else
    echo "✅ wp-content.zip found"
fi

if [ ! -f "$SQL_FILE_GZ" ]; then
    echo "⚠️  dB.sql.gz not found: $SQL_FILE_GZ"
    echo "   → Database import will be skipped"
else
    echo "✅ dB.sql.gz found"
fi



      echo "Setting permissions..."

MARKER_FILE="/srv/docker/projects/playground-testing/local/local-playground-testing-wordpress/.setup_done"

if [ -f "$MARKER_FILE" ]; then
    echo "✅ First-time setup already completed. Skipping heavy operations..."
    SKIP_HEAVY=true
else
    SKIP_HEAVY=false
fi

if [ "$SKIP_HEAVY" = true ]; then
  docker compose down 2>/dev/null || true
  sudo chown -R $USER:www-data /srv/docker/projects/playground-testing/local/local-playground-testing-wordpress 2>/dev/null || true
  sudo chown -R www-data:www-data /srv/docker/projects/playground-testing/local/local-playground-testing-wordpress/volumes/code/wp-content

  sudo chmod g+s /srv/docker/projects/playground-testing/local/local-playground-testing-wordpress
  sudo chattr -R -i /srv/docker/projects/playground-testing/local/local-playground-testing-wordpress 2>/dev/null || true
  find /srv/docker/projects/playground-testing/local/local-playground-testing-wordpress -type d -exec sudo chmod 755 {} \; 2>/dev/null || true
  find /srv/docker/projects/playground-testing/local/local-playground-testing-wordpress -type f -exec sudo chmod 644 {} \; 2>/dev/null || true
  sudo chmod -R 775 /srv/docker/projects/playground-testing/local/local-playground-testing-wordpress/volumes/code/wp-content
  sudo chown root:root /opt/projects/playground-testing/local/local-playground-testing-wordpress/Dockerfile 2>/dev/null || true
  sudo chmod 644 /opt/projects/playground-testing/local/local-playground-testing-wordpress/Dockerfile 2>/dev/null || true
  sudo chmod +x /srv/docker/projects/playground-testing/local/local-playground-testing-wordpress/setup.sh 2>/dev/null || true
fi
echo "Starting containers..."
docker compose up -d




# ----------------------------
# WordPress automation
# ----------------------------


echo "Starting containers..."
docker compose up -d

for i in {1..30}; do
    CONTAINER=$(docker compose ps -q local-playground-testing-wordpress)
    if [ -n "$CONTAINER" ]; then
        echo "✅ WordPress container is running: $CONTAINER"
        break
    fi
    echo "Waiting for WordPress container to start... ($i/30)"
    sleep 2
done

if [ -z "$CONTAINER" ]; then
    echo "❌ WordPress container failed to start"
    exit 1
fi

sleep 10  # Wait for containers to start



# DB import (supports .sql.gz)
# DB import (supports .sql.gz)


    # --------- DB Import ---------
    if [ -f "$SQL_FILE_GZ" ]; then
        MYSQL_CONTAINER=$(docker compose ps -q local-playground-testing-wordpress_mysql)
        DB_NAME=$(grep WORDPRESS_DB_NAME "$DOCKER_PATH/.env" | cut -d '=' -f2)
        DB_USER=$(grep WORDPRESS_DB_USER "$DOCKER_PATH/.env" | cut -d '=' -f2)
        ROOT_PASS=$(grep MYSQL_ROOT_PASSWORD "$DOCKER_PATH/.env" | cut -d '=' -f2)

        if [ -z "$MYSQL_CONTAINER" ]; then
        echo "❌ MySQL container not found for local-playground-testing-wordpress_mysql"
            exit 1
        fi

        echo "⏳ Waiting for MySQL container to be ready..."
        for i in {1..60}; do
            if docker exec "$MYSQL_CONTAINER" mysql -uroot -p"$ROOT_PASS" -e "SELECT COUNT(*) FROM mysql.user;" >/dev/null 2>&1; then
                echo "✅ MySQL is ready."
                break
            fi
            echo "Waiting... ($i/60)"
            sleep 3
        done

        docker cp "$SQL_FILE_GZ" "$MYSQL_CONTAINER:/tmp/dB.sql.gz"

        echo "🔧 Ensuring database '$DB_NAME' exists..."
        docker exec -i "$MYSQL_CONTAINER" mysql -uroot -p"$ROOT_PASS" -e "
            CREATE DATABASE IF NOT EXISTS $DB_NAME;
            GRANT ALL ON $DB_NAME.* TO '$DB_USER'@'%';
            FLUSH PRIVILEGES;
        "

        echo "📥 Importing database..."
        docker exec -i "$MYSQL_CONTAINER" bash -c "gunzip -c /tmp/dB.sql.gz | mysql -uroot -p'$ROOT_PASS' '$DB_NAME'"
        echo "✅ Database imported"
    fi

    # --------- wp-content Replacement ---------
    WP_CONTENT_PATH="$PROJECT_PATH/volumes/code/wp-content"
    if [ -f "$ZIP_FILE" ]; then
        echo "📦 Replacing wp-content..."
        rm -rf "$WP_CONTENT_PATH"/* "$WP_CONTENT_PATH"/.[!.]* "$WP_CONTENT_PATH"/..?* 2>/dev/null || true
        TMP_DIR=$(mktemp -d)
        unzip -q -o "$ZIP_FILE" -d "$TMP_DIR"
        if [ -d "$TMP_DIR/wp-content" ]; then
            sudo rsync -a --ignore-existing "$TMP_DIR/wp-content/" "$WP_CONTENT_PATH"/
        else
            sudo rsync -a --ignore-existing "$TMP_DIR/" "$WP_CONTENT_PATH"/
        fi
        sudo chown -R www-data:www-data "$WP_CONTENT_PATH"
        sudo chmod -R 755 "$WP_CONTENT_PATH"
        
        sudo find "$WP_CONTENT_PATH" -type d -exec chmod 755 {} +;
        sudo find "$WP_CONTENT_PATH" -type f -exec chmod 644 {} +;


        sudo chmod -R 775 "$WP_CONTENT_PATH/uploads" "$WP_CONTENT_PATH/upgrades"
        rm -rf "$TMP_DIR"
        echo "✅ wp-content replaced"
    fi


    # --------- Mark first-time setup done ---------
    touch "$MARKER_FILE"


# Domain replacement (optional parameters)
OLD_DOMAIN="${1:-}"
NEW_DOMAIN="${2:-}"

if [ -f "$SQL_FILE_GZ" ]; then
    if [ -n "$OLD_DOMAIN" ] && [ -n "$NEW_DOMAIN" ]; then
        echo "🌐 Replacing domain in WordPress and Elementor..."
        docker exec "$CONTAINER" wp search-replace "$OLD_DOMAIN" "$NEW_DOMAIN" --skip-columns=guid --allow-root
        docker exec "$CONTAINER" wp search-replace "$OLD_DOMAIN" "$NEW_DOMAIN" --skip-columns=guid --include-columns=post_content,meta_value --allow-root
        docker exec "$CONTAINER" wp eval "
            if (class_exists('ElementorPlugin')) {
                ElementorPlugin::$instance->files_manager->clear_cache();
                delete_option('elementor_css_print_method');
                delete_transient('elementor_remote_info_api_data_' . ELEMENTOR_VERSION);
            }
        " --allow-root 2>/dev/null || true
        docker exec "$CONTAINER" wp cache flush --allow-root
        docker exec "$CONTAINER" wp transient delete --all --allow-root 2>/dev/null || true
        docker exec "$CONTAINER" wp option update elementor_css_print_method 'internal' --allow-root 2>/dev/null || true
        echo "✅ Domain replacement and Elementor fix completed"
    else
        echo "ℹ️ OLD_DOMAIN or NEW_DOMAIN not set, skipping domain replacement"
        echo "ℹ️ Usage: ./setup.sh old-domain.com localhost:8176"
    fi


    echo "🔧 Applying additional Elementor optimizations..."
    docker exec "$CONTAINER" wp eval '
    if (class_exists("ElementorPlugin")) {
        if (method_exists(ElementorPlugin::$instance->files_manager, "clear_cache")) {
            ElementorPlugin::$instance->files_manager->clear_cache();
        }
        delete_option("elementor_css_print_method");
        update_option("elementor_css_print_method", "internal");
        delete_transient("elementor_remote_info_api_data");
        delete_option("elementor_scheme_color-picker");
          delete_option("elementor_scheme_typography");
    }
    ' --allow-root 2>/dev/null || true

    docker exec "$CONTAINER" wp elementor flush_css --allow-root 2>/dev/null || true
    docker exec "$CONTAINER" wp elementor replace_urls --from="$OLD_DOMAIN" --to="$NEW_DOMAIN" --allow-root 2>/dev/null || true
    docker exec "$CONTAINER" wp transient delete --all --allow-root 2>/dev/null || true
    echo "✅ demo-sites-lilyglow is now running on port"
fi


echo "✅ local-playground-testing-wordpress is now running on port 8125"
