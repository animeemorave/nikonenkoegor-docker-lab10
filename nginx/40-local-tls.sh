#!/bin/sh
set -eu

tls_dir=/etc/nginx/tls
mkdir -p "$tls_dir"
umask 077

if [ ! -s "$tls_dir/localhost.crt" ] || [ ! -s "$tls_dir/localhost.key" ]; then
    openssl req -x509 -nodes -newkey rsa:2048 -sha256 -days 365 \
        -keyout "$tls_dir/localhost.key" \
        -out "$tls_dir/localhost.crt" \
        -subj '/CN=localhost' \
        -addext 'subjectAltName=DNS:localhost,IP:127.0.0.1,IP:::1'
fi
