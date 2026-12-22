FROM node:24.24.0-alpine3.25 AS build
WORKDIR /build
COPY package.json package-lock.json ./
RUN npm ci
COPY . .
RUN npm run build

FROM ghcr.io/nginx/nginx-unprivileged:1.30.9-alpine-slim
COPY nginx.conf.template /etc/nginx/templates/default.conf.template
COPY --from=build /build/dist /usr/share/nginx/html
ENV BACKEND_URL=http://backend:8000
USER 101
EXPOSE 8080
