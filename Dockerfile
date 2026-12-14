# syntax=docker/dockerfile:1

# ---------- build stage ----------
FROM debian:bookworm-slim AS build

ARG HUGO_VERSION=0.167.0
# Optional: override baseURL from hugo.toml at build time
#   docker build --build-arg BASE_URL=https://sbcc.example.org/ .
ARG BASE_URL=""
ARG TARGETARCH

RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates curl git \
 && rm -rf /var/lib/apt/lists/*

RUN curl -fsSL "https://github.com/gohugoio/hugo/releases/download/v${HUGO_VERSION}/hugo_extended_${HUGO_VERSION}_linux-${TARGETARCH:-amd64}.tar.gz" \
    | tar -xz -C /usr/local/bin hugo \
 && hugo version

WORKDIR /src
COPY . .

RUN if [ -n "$BASE_URL" ]; then \
      hugo --minify --baseURL "$BASE_URL"; \
    else \
      hugo --minify; \
    fi

# ---------- runtime stage ----------
FROM nginx:alpine

COPY <<'EOF' /etc/nginx/conf.d/default.conf
server {
    listen 80;
    listen [::]:80;
    server_name _;

    root /usr/share/nginx/html;
    index index.html;

    location / {
        try_files $uri $uri/ =404;
    }

    error_page 404 /404.html;

    # Hugo fingerprints CSS/JS, so long caching is safe for assets
    location ~* \.(css|js|png|jpg|jpeg|gif|svg|webp|ico|woff2?)$ {
        expires 7d;
        add_header Cache-Control "public";
    }
}
EOF

COPY --from=build /src/public /usr/share/nginx/html

EXPOSE 80
