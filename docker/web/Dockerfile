# syntax=docker/dockerfile:1.7
# ---------------------------------------------------------------------------
#  Web del curso: compila el Markdown de content/ a HTML estático y lo sirve
#  con nginx, que además hace de proxy hacia la terminal del laboratorio.
# ---------------------------------------------------------------------------
FROM node:24-alpine AS build
WORKDIR /src/web
COPY web/package.json web/package-lock.json ./
RUN npm ci --no-audit --no-fund
COPY web/ ./
COPY content/ /src/content/
RUN node build.mjs

FROM nginx:1.29-alpine
COPY docker/web/nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=build /src/web/dist /usr/share/nginx/html
EXPOSE 80
HEALTHCHECK --interval=30s --timeout=3s CMD wget -qO- http://127.0.0.1/ >/dev/null || exit 1
