FROM nginx:1.31.11

# We need to remove the default server.
RUN rm /etc/nginx/conf.d/default.conf

COPY ./nginx/ /etc/nginx/

# Startup check of the required configuration.
COPY --chmod=0755 ./entrypoint.d/ /docker-entrypoint.d/

EXPOSE 443
