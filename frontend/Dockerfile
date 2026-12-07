# ============================================================================
# Tier 1 - Frontend image (Nginx static site + /api reverse proxy)
# ============================================================================
FROM nginx:alpine

# Nginx site configuration (proxy /api -> backend-service:5000)
COPY nginx.conf /etc/nginx/conf.d/default.conf

# Static application files
COPY index.html /usr/share/nginx/html/index.html
COPY css /usr/share/nginx/html/css
COPY js /usr/share/nginx/html/js

# The browser talks to the same origin: Nginx proxies /api to the backend
# Service. The source config.js is left untouched; only the container copy is
# switched from the local URL to "/api".
RUN sed -i 's#window.APP_CONFIG = { API_BASE_URL: .* };#window.APP_CONFIG = { API_BASE_URL: "/api" };#' \
    /usr/share/nginx/html/js/config.js \
    && grep -n "API_BASE_URL" /usr/share/nginx/html/js/config.js

EXPOSE 80

HEALTHCHECK --interval=30s --timeout=3s --retries=3 \
  CMD wget -q -O /dev/null http://127.0.0.1/ || exit 1
