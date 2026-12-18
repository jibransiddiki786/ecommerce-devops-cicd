pipeline {
    agent any

    options {
        disableConcurrentBuilds()
        timeout(time: 30, unit: 'MINUTES')
    }

    environment {
        IMAGE_NAME = 'ecommerce-app'
    }

    stages {

        stage('Checkout Verification') {
            steps {
                sh 'git log -1 --oneline'
            }
        }

        stage('Validate Environment') {
            steps {
                sh '''
                    whoami
                    git --version
                    docker --version
                    docker compose version
                    docker ps
                '''
            }
        }

        stage('Validate Project Files') {
            steps {
                sh '''
                    test -f Dockerfile
                    test -f docker-compose.yml
                    test -f scripts/setup-app.sh
                    bash -n scripts/setup-app.sh
                    bash -n scripts/deploy.sh
                    DEPLOY_IMAGE="$IMAGE_NAME:build-$BUILD_NUMBER" docker compose -f compose.cd.yml config -q
                    docker compose config -q
                '''
            }
        }

        stage('Application Setup') {
            steps {
                sh 'bash scripts/setup-app.sh'
            }
        }

        stage('Automated Testing') {
            steps {
                sh 'docker build --target test -t "ecommerce-test:build-$BUILD_NUMBER" .'
                sh 'docker run --rm "ecommerce-test:build-$BUILD_NUMBER"'
            }
        }

        stage('Docker Image Build') {
            steps {
                sh '''
                    docker build --build-arg APK_REFRESH="$BUILD_NUMBER" -t "$IMAGE_NAME:build-$BUILD_NUMBER" .
                '''
            }
        }

        stage('Verify Docker Image') {
            steps {
                sh '''
                    docker image inspect "$IMAGE_NAME:build-$BUILD_NUMBER" --format='Image ID: {{.Id}}'
                '''
            }
        }

        stage('Trivy Security Scan') {
            steps {
                sh '''
                    set -eu

                    rm -f trivy-report.txt

                    tmpdir=$(mktemp -d)

                    trap 'rm -rf "$tmpdir"' EXIT

                    docker save -o "$tmpdir/image.tar" "$IMAGE_NAME:build-$BUILD_NUMBER"

                    docker run --rm \
                      -v trivy-cache:/root/.cache/trivy \
                      -v "$tmpdir:/reports:ro" \
                      aquasec/trivy:0.76.1 image \
                      --input /reports/image.tar \
                      --scanners vuln \
                      --severity HIGH,CRITICAL \
                      --timeout 15m \
                      --exit-code 1 \
                      --format table > trivy-report.txt || {
                        cat trivy-report.txt
                        exit 1
                    }

                    cat trivy-report.txt
                '''
            }

            post {
                always {
                    archiveArtifacts artifacts: 'trivy-report.txt',
                                     allowEmptyArchive: true
                }
            }
        }
        stage('Deploy and verify localhost 8083') {
            steps {
                sh 'bash scripts/deploy.sh "$IMAGE_NAME:build-$BUILD_NUMBER"'
            }
        }
    }

    post {
        success {
            echo 'Tests and scan passed. Local deployment verified on port 8083.'
        }

        failure {
            echo 'Pipeline failed. Check console logs.'
        }

        always {
            echo 'Pipeline execution completed.'
        }
    }
}

