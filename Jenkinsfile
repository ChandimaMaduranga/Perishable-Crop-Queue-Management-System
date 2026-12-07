pipeline {
    agent {
        label 'rootless-user-agent'
    }

    options {
        skipDefaultCheckout(true)
        disableConcurrentBuilds()
        timestamps()
    }

    stages {

        stage('Checkout GitHub') {
            steps {
                checkout scm
            }
        }

        stage('Verify Project Files') {
            steps {
                sh '''
                    echo "Checking CropQueue project files..."

                    test -f backend/Dockerfile
                    test -f frontend/Dockerfile
                    test -f docker-compose.yml
                    test -f backend/package-lock.json
                    test -f frontend/package-lock.json

                    echo "Project files verified!"
                    git rev-parse --short HEAD
                '''
            }
        }

	stage('FIFO Unit Tests') {
    steps {
        sh '''
            echo "Running CropQueue FIFO unit tests..."

            docker run --rm \
              -v "$PWD/backend:/app:ro" \
              -w /app \
              node:22-alpine \
              node --test test/distributionService.test.js
        '''
    }
}

        stage('Backend Dependency Security Scan') {
            steps {
                sh '''
                    echo "Scanning backend npm dependencies..."

                    docker run --rm \
                      -v "$PWD/backend:/app:ro" \
                      -w /app \
                      node:22-alpine \
                      npm audit --audit-level=moderate
                '''
            }
        }

        stage('Frontend Dependency Security Scan') {
            steps {
                sh '''
                    echo "Scanning frontend npm dependencies..."

                    docker run --rm \
                      -v "$PWD/frontend:/app:ro" \
                      -w /app \
                      node:22-alpine \
                      npm audit --audit-level=moderate
                '''
            }
        }

        stage('Build Backend Image') {
            steps {
                sh '''
                    echo "Building CropQueue backend..."

                    docker build \
                      -t cropqueue-backend:ci-${BUILD_NUMBER} \
                      ./backend
                '''
            }
        }
        stage('Authentication and Authorization Security Tests') {
            steps {
                sh '''
                    echo "Running JWT and RBAC security tests..."
                    docker run --rm -v "$PWD/backend/test:/app/test:ro" --entrypoint node "cropqueue-backend:ci-${BUILD_NUMBER}" --test /app/test/authSecurity.test.js
                '''
            }
        }

        stage('Build Frontend Image') {
            steps {
                sh '''
                    echo "Building CropQueue frontend..."

                    docker build \
                      -t cropqueue-frontend:ci-${BUILD_NUMBER} \
                      ./frontend
                '''
            }
        }

        stage('Verify Docker Images') {
            steps {
                sh '''
                    docker image inspect \
                      cropqueue-backend:ci-${BUILD_NUMBER} \
                      > /dev/null

                    docker image inspect \
                      cropqueue-frontend:ci-${BUILD_NUMBER} \
                      > /dev/null

                    echo "Both Docker images verified!"
                '''
            }
        }

        stage('Push Images and Signed Release') {
            steps {
                withCredentials([usernamePassword(
                    credentialsId: 'cropqueue-dockerhub',
                    usernameVariable: 'DOCKERHUB_USER',
                    passwordVariable: 'DOCKERHUB_TOKEN'
                ), file(
                    credentialsId: 'cropqueue-release-signing-key',
                    variable: 'RELEASE_SIGNING_KEY'
                )]) {
                    sh '''
                        set +x
                        set -eu

                        test "$DOCKERHUB_USER" = "chandima0925"
                        test "$(docker context show)" = "rootless"

                        command -v openssl > /dev/null
                        test -s "$RELEASE_SIGNING_KEY"

                        bash -n cd/release.sh
                        bash -n cd/publish-release.sh

                        docker_host=$(docker context inspect rootless --format '{{.Endpoints.docker.Host}}')
                        unset DOCKER_CONTEXT

                        cfg=$(mktemp -d)
                        trap 'rm -rf -- "$cfg"' EXIT

                        printf '%s' '{"auths":{"https://index.docker.io/v1/":{}}}' > "$cfg/config.json"

                        printf '%s' "$DOCKERHUB_TOKEN" | docker --config "$cfg" --host "$docker_host" login --username "$DOCKERHUB_USER" --password-stdin

                        for component in backend frontend
                        do
                            local_image="cropqueue-$component:ci-${BUILD_NUMBER}"
                            remote_image="$DOCKERHUB_USER/cropqueue-$component:ci-${BUILD_NUMBER}"

                            docker --config "$cfg" --host "$docker_host" tag "$local_image" "$remote_image"
                            docker --config "$cfg" --host "$docker_host" push "$remote_image"
                        done

                        echo "Application images published."

                        bash cd/publish-release.sh "$docker_host" "$cfg" "$RELEASE_SIGNING_KEY" "$BUILD_NUMBER"

                        echo "Signed release published successfully."
                    '''
                }
            }
        }

    }

    post {
        success {
            echo 'CropQueue CI + Dependency Security Scans SUCCESS!'
        }

        failure {
            echo 'CropQueue CI/CD FAILED! Check build or security scan.'
        }
    }
}
