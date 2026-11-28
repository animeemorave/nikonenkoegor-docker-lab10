FROM nginx:alpine

RUN apk add --no-cache openssl
COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY --chmod=755 40-local-tls.sh /docker-entrypoint.d/40-local-tls.sh
