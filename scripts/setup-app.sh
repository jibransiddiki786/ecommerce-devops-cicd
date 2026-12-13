#!/bin/bash

set -e

cd "$(dirname "$0")/.."

REPO_URL="https://github.com/jeffersonRibeiro/react-shopping-cart.git"

if [ ! -d "app/.git" ]; then
    echo "Cloning application..."
    git clone "$REPO_URL" app
fi

cd app

git checkout --detach 069c143

echo "Synchronizing dependencies..."

sudo docker run --rm \
    --user "$(id -u):$(id -g)" \
    -e HOME=/tmp \
    -v "$PWD":/app \
    -w /app \
    node:22-bookworm-slim \
    npm install --package-lock-only \
    --ignore-scripts --no-audit --no-fund

echo "Application setup completed!"
