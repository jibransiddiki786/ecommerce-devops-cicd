# Stage 1 - Build
FROM node:22-bookworm-slim AS builder

WORKDIR /app

COPY app/package.json app/package-lock.json ./

RUN npm ci --no-audit --no-fund

COPY app/ .

RUN npm run build

# Stage 2 - Production
FROM nginx:alpine

COPY --from=builder /app/build /usr/share/nginx/html

EXPOSE 80

CMD ["nginx", "-g", "daemon off;"]
