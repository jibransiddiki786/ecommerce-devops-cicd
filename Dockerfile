# Stage 1 - Install Dependencies
FROM node:22-bookworm-slim AS dependencies

WORKDIR /app

COPY app/package.json app/package-lock.json ./

RUN npm ci --no-audit --no-fund

COPY app/ .

# Stage 2 - Automated Testing
FROM dependencies AS test

ENV CI=true

CMD ["npm", "test", "--", "--watchAll=false", "--runInBand"]

# Stage 3 - Application Build
FROM dependencies AS builder

RUN npm run build

# Stage 4 - Production
FROM nginx:alpine AS production

ARG APK_REFRESH
RUN apk upgrade --no-cache busybox busybox-binsh ssl_client

COPY --from=builder /app/build /usr/share/nginx/html

EXPOSE 80

CMD ["nginx", "-g", "daemon off;"]
