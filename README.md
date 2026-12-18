# E-commerce CI/CD with Jenkins and Docker

A local delivery pipeline for a React storefront. Jenkins runs the application tests, builds a numbered Nginx image, scans it with Trivy and deploys it with Docker Compose. If the new container fails its health check, a Bash script restores the previous image and reports the failed release.

I built the pipeline, container setup and rollback logic on Ubuntu 24.04 under WSL. The storefront and its tests come from [Jefferson Ribeiro’s React Shopping Cart](https://github.com/jeffersonRibeiro/react-shopping-cart/tree/069c143463023c53252881a4105a22c80d2001c4).

## Results from the lab

| Run | What happened | Outcome |
| --- | --- | --- |
| [Build #6](https://github.com/jibransiddiki786/ecommerce-devops-cicd/commit/4ded990408b862a7c1eaa2268ce3e19f9a83b3c4) | All 28 tests passed. Trivy reported 6 HIGH findings. | Jenkins skipped deployment. The running service stayed in place. |
| [Build #8](https://github.com/jibransiddiki786/ecommerce-devops-cicd/commit/3f4d1ab9fbe77d56a25b76adb83c5702f974d871) | 28 tests across 18 suites passed. The runtime image scan reported 0 HIGH and 0 CRITICAL findings. | `ecommerce-app:build-8` became healthy and returned HTTP 200 on port 8083. |
| Isolated rollback drill | A candidate started without Nginx and failed its health check on port 18083. | The script restored Build #8 and verified HTTP 200. The original container on 8083 kept its ID. |

The build links point to the source revisions used in the local Jenkins runs.

## Release flow

```mermaid
flowchart TD
    A["Check out the pipeline and prepare the app"] --> B["Run tests in Docker"]
    B -->|Pass| C["Build the numbered Nginx image"]
    C --> D{"Trivy scan passed?"}
    B -->|Fail| E["Stop before deployment"]
    D -->|No| E
    D -->|Yes| F{"Previous release healthy?"}
    F -->|No| E
    F -->|Yes| G["Replace the Compose container"]
    G --> H{"Healthy and HTTP 200?"}
    H -->|Yes| I["Mark the release successful"]
    H -->|No| J["Restore and verify the previous image"]
    J --> K["Report recovery status and fail the release"]
```

- [Jenkinsfile](Jenkinsfile) disables concurrent builds and archives the Trivy report. The verified run used **Build Now**.
- [Dockerfile](Dockerfile) separates dependencies, tests, the React build and the Nginx runtime. Only the compiled site is copied from the builder into the runtime image.
- [Deployment script](scripts/deploy.sh) matches the previous tag to its image ID and checks the running service before replacement. It waits up to 60 seconds for [Compose health checks](compose.cd.yml), then requests the root page from the host.

## Try the storefront locally

Use Bash, Git, curl, Docker Engine and Docker Compose v2 with support for `--wait`. The initial setup needs internet access. Run the commands from an account with Docker access.

```bash
git clone https://github.com/jibransiddiki786/ecommerce-devops-cicd.git
cd ecommerce-devops-cicd
bash scripts/setup-app.sh
docker build --target test -t ecommerce-test:local .
docker run --rm ecommerce-test:local
docker compose up -d --build --wait
curl -I http://127.0.0.1:8081/
```

The [setup script](scripts/setup-app.sh) checks out upstream revision `069c143` into the ignored `app/` directory and synchronizes the lockfile. Expect HTTP 200 from the [standalone demo](docker-compose.yml). Run `docker compose down` from this directory to stop the demo.

## Run the Jenkins pipeline

Use a trusted Jenkins agent with Bash, Git, curl and access to the deployment host’s Docker daemon. This lab keeps images on one machine. Keep the previous image available for rollback.

<details>
<summary><strong>First deployment on a fresh machine</strong></summary>

The deployment script originally used a local `build-5` image as its first fallback. A new machine will not have that image. After the tests above pass, prepare a scanned baseline once on the same Docker daemon Jenkins will use. Run this only on a fresh host with port 8083 free.

```bash
(
  set -eu
  export DEPLOY_IMAGE=ecommerce-app:build-0
  docker build --build-arg APK_REFRESH="$(date +%s)" -t "$DEPLOY_IMAGE" .
  tmpdir=$(mktemp -d)
  trap 'rm -rf "$tmpdir"' EXIT
  docker save -o "$tmpdir/image.tar" "$DEPLOY_IMAGE"
  docker run --rm -v trivy-cache:/root/.cache/trivy \
    -v "$tmpdir:/reports:ro" aquasec/trivy:0.76.1 image \
    --input /reports/image.tar --scanners vuln --severity HIGH,CRITICAL \
    --timeout 15m --exit-code 1
  docker compose -p ecommerce-cd -f compose.cd.yml up -d --no-build --pull never --wait
  curl -fsS -o /dev/null -w 'HTTP %{http_code}\n' http://127.0.0.1:8083/
)
```

Confirm HTTP 200 before starting the Jenkins job. The existing Compose container becomes the fallback for the next release.

</details>

1. Create a **Pipeline** job and select **Pipeline script from SCM**.
2. Choose Git, enter this repository’s clone URL and set the branch to `*/main`. Use `Jenkinsfile` as the script path.
3. Select **Build Now**. Review **Console Output** and the archived `trivy-report.txt`.
4. Check the deployed image, its health and the host response.

```bash
docker inspect ecommerce-cd-web-1 --format '{{.Config.Image}} | {{.State.Health.Status}}'
curl -sS -o /dev/null -w 'HTTP %{http_code}\n' http://127.0.0.1:8083/
```

## What I learned from two failures

**A cached upgrade blocked Build #6.** Docker reused the Alpine package layer. Trivy found two CVEs across three packages, producing six HIGH entries. I passed the Jenkins build number as `APK_REFRESH` immediately before the package upgrade. Build #8 refreshed `busybox`, `busybox-binsh` and `ssl_client` to `1.37.0-r35`. The scan passed with the same severity threshold.

**A failed release can still recover cleanly.** I ran the rollback drill from Bash in a temporary Compose project on port 18083. The test image ran `sleep` instead of Nginx. The script returned exit code 1 after recovery so a faulty release would still be marked as failed. Exit code 2 on the rollback path signals that the restore also failed.

```text
Deploy failed. Restoring ecommerce-app:build-8
Starting ecommerce-app:build-8 on localhost:18083
HTTP 200
Rollback verified. Failing this build.
```

## Scope and limits

This is a single-host lab. Replacing one container can briefly interrupt requests. The HTTP checks cover the root page. A complete checkout flow needs separate browser tests. The scan results apply to the final runtime image and the vulnerability database used for that run.
