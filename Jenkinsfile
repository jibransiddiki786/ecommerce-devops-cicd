pipeline {
    agent any

    stages {
        stage('Checkout Verification') {
            steps {
                echo 'Checking GitHub repository'
                sh 'git log -1 --oneline'
            }
        }

        stage('Validate Project Files') {
            steps {
                sh '''
                    test -f Dockerfile
                    test -f docker-compose.yml
                    test -f scripts/setup-app.sh
                '''
            }
        }

        stage('Check Environment') {
            steps {
                sh '''
                    whoami
                    git --version
                    docker --version
                    docker compose version
                '''
            }
        }
    }

    post {
        success {
            echo 'Pipeline validation successful!'
        }
        failure {
            echo 'Pipeline validation failed!'
        }
    }
}
