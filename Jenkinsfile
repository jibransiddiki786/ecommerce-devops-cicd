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
                    docker compose config -q
                '''
            }
        }

        stage('Application Setup') {
            steps {
                sh 'bash scripts/setup-app.sh'
            }
        }

        stage('Docker Image Build') {
            steps {
                sh '''
                    docker build \
                    -t "$IMAGE_NAME:build-$BUILD_NUMBER" .
                '''
            }
        }

        stage('Verify Docker Image') {
            steps {
                sh '''
                    docker image inspect \
                    "$IMAGE_NAME:build-$BUILD_NUMBER" \
                    --format='Image ID: {{.Id}}'
                '''
            }
        }
    }

    post {
        success {
            echo 'Docker image built successfully!'
        }

        failure {
            echo 'Pipeline failed. Check console logs.'
        }

        always {
            echo 'Pipeline execution completed.'
        }
    }
}
