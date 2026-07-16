#!/bin/sh
set -eu

# The DuckDB UI only listens on localhost inside the container, so a small
# nginx proxy publishes it on the container's network interface.
published_port="${DUCKDB_UI_PORT:-4213}"
backend_port="${DUCKDB_UI_BACKEND_PORT:-4214}"

cat >/tmp/nginx.conf <<EOF
worker_processes 1;
pid /tmp/nginx.pid;

events {
  worker_connections 1024;
}

http {
  server {
    listen ${published_port};

    location / {
      proxy_http_version 1.1;
      proxy_buffering off;
      proxy_request_buffering off;
      proxy_set_header Host localhost:${backend_port};
      proxy_set_header Referer http://localhost:${backend_port}/;
      proxy_set_header Origin http://localhost:${backend_port};
      proxy_pass http://[::1]:${backend_port};
    }
  }
}
EOF

nginx -c /tmp/nginx.conf -g 'daemon off;' &
proxy_pid=$!

cleanup() {
  kill "$proxy_pid" 2>/dev/null || true
}

trap cleanup EXIT INT TERM

exec python /app/start_ui.py
