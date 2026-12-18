#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
target=${1:?Expected ecommerce-app:build-N}
[[ "$target" =~ ^ecommerce-app:build-[0-9]+$ ]] || exit 2
export DEPLOY_IMAGE="$target"
dc=(docker compose -p ecommerce-cd -f compose.cd.yml)
"${dc[@]}" config -q
docker image inspect "$target" >/dev/null

check_http() {
    local code
    code=$(curl --noproxy '*' -sS --max-time 5 -o /dev/null -w '%{http_code}' http://127.0.0.1:8083/) || return 1
    echo "HTTP $code"
    [[ "$code" == 200 ]]
}

deploy() {
    export DEPLOY_IMAGE="$1"
    echo "Starting $1 on localhost:8083"
    "${dc[@]}" up -d --no-build --pull never --wait --wait-timeout 60 || return 1
    check_http
}

old=$("${dc[@]}" ps -aq web)
if [[ -z "$old" ]]; then
    echo "First run: preparing Build #5 as the fallback"
    deploy ecommerce-app:build-5 || { echo "Baseline failed. Check port 8083 and build-5."; exit 1; }
    old=$("${dc[@]}" ps -q web)
    [[ -n "$old" ]] || exit 1
fi

previous=$(docker inspect -f '{{.Config.Image}}' "$old")
[[ "$previous" =~ ^ecommerce-app:build-[0-9]+$ ]] || exit 1
old_id=$(docker inspect -f '{{.Image}}' "$old")
tag_id=$(docker image inspect -f '{{.Id}}' "$previous")
[[ "$tag_id" == "$old_id" ]] || { echo "Fallback tag changed. Stopping."; exit 1; }
[[ $(docker inspect -f '{{.State.Health.Status}}' "$old") == healthy ]] && check_http || {
    echo "Previous deployment is not healthy. Stopping before replacement."
    exit 1
}

if deploy "$target"; then
    echo "Verified $target on localhost:8083"
    exit 0
fi
echo "Deploy failed. Restoring $previous"
if deploy "$previous"; then
    echo "Rollback verified. Failing this build."
    exit 1
fi
echo "ROLLBACK FAILED. Inspect ecommerce-cd containers and logs."
exit 2
