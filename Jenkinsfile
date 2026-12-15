pipeline {
    agent {
        label 'rootless-user-agent'
    }

    options {
        skipDefaultCheckout(true)
        disableConcurrentBuilds()
        timestamps()
    }

    triggers {
        pollSCM('H/2 * * * *')
    }

    environment {
        AWS_PROFILE = 'cropqueue'
        AWS_REGION = 'ap-southeast-2'
        AWS_PAGER = ''
        TF_VAR_allowed_ssh_cidr = '212.104.229.210/32'
        TF_VAR_enable_public_https = 'true'
        TF_VAR_additional_ssh_cidrs = '["192.248.50.253/32"]'
    }

    stages {

        stage('Checkout GitHub') {
            steps {
                checkout scm
            }
        }

        stage('CI - Basic Test') {
            steps {
                sh '''
                    docker run --rm \
                      -v "$PWD/backend:/app:ro" \
                      -w /app \
                      node:22-alpine \
                      node --test test/distributionService.test.js
                '''
            }
        }

        stage('CI - Docker Build') {
            steps {
                sh '''
                    docker build \
                      -t cropqueue-backend:ci-${BUILD_NUMBER} \
                      ./backend

                    docker build \
                      -t cropqueue-frontend:ci-${BUILD_NUMBER} \
                      ./frontend
                '''
            }
        }

        stage('CI - Docker Hub Push') {
            steps {
                withCredentials([
                    usernamePassword(
                        credentialsId: 'cropqueue-dockerhub',
                        usernameVariable: 'DOCKERHUB_USER',
                        passwordVariable: 'DOCKERHUB_TOKEN'
                    )
                ]) {
                    sh '''
                        set +x
                        set -eu

                        test "$DOCKERHUB_USER" = "chandima0925"

                        docker_host=$(docker context inspect rootless \
                          --format '{{.Endpoints.docker.Host}}')

                        unset DOCKER_CONTEXT

                        cfg=$(mktemp -d)
                        trap 'rm -rf -- "$cfg"' EXIT

                        printf '%s' "$DOCKERHUB_TOKEN" |
                          docker --config "$cfg" \
                          --host "$docker_host" login \
                          --username "$DOCKERHUB_USER" \
                          --password-stdin

                        tag="jenkins-${BUILD_NUMBER}-$(git rev-parse --short HEAD)"

                        for component in backend frontend
                        do
                            local_image="cropqueue-$component:ci-${BUILD_NUMBER}"
                            remote_image="$DOCKERHUB_USER/cropqueue-$component:$tag"

                            docker --config "$cfg" \
                              --host "$docker_host" \
                              tag "$local_image" "$remote_image"

                            docker --config "$cfg" \
                              --host "$docker_host" \
                              push "$remote_image"

                            digest=$(docker --config "$cfg" \
                              --host "$docker_host" image inspect \
                              --format '{{range .RepoDigests}}{{println .}}{{end}}' \
                              "$remote_image" |
                              grep "^$DOCKERHUB_USER/cropqueue-$component@sha256:" |
                              head -n 1)

                            test -n "$digest"
                            echo "$digest" > ".${component}-image"
                        done
                    '''
                }
            }
        }

        stage('Terraform Infrastructure') {
            steps {
                sh '''
                    set -eu

                    export TF_VAR_public_key_path="$HOME/.ssh/cropqueue-aws.pub"

                    STATE="$HOME/.local/share/cropqueue/terraform/terraform.tfstate"

                    test -s "$STATE"

                    aws sts get-caller-identity > /dev/null

                    terraform -chdir=terraform init -input=false
                    terraform -chdir=terraform validate

                    temp=$(mktemp -d)
                    chmod 700 "$temp"
                    trap 'rm -rf -- "$temp"' EXIT

                    terraform -chdir=terraform plan \
                      -input=false \
                      -state="$STATE" \
                      -out="$temp/plan"

                    terraform -chdir=terraform show \
                      -json "$temp/plan" > "$temp/plan.json"

                    python3 - "$temp/plan.json" <<'PY'
import json
import sys
from pathlib import Path

plan = json.load(open(sys.argv[1]))

for resource in plan.get("resource_changes", []):
    actions = resource["change"]["actions"]
    if "delete" in actions or "create" in actions:
        raise SystemExit(
            "Unsafe infrastructure change: " + resource["address"]
        )

outputs = plan["planned_values"]["outputs"]
ip = outputs["public_ip"]["value"]

Path(".deploy-host").write_text(ip)
print("Existing infrastructure verified.")
PY
                '''
            }
        }

        stage('Ansible Configuration') {
            steps {
                sh '''
                    set -eu

                    IP=$(cat .deploy-host)

                    ansible all \
                      -i "$IP," \
                      -u ubuntu \
                      --private-key "$HOME/.ssh/cropqueue-jenkins" \
                      -m ping

                    ansible-playbook \
                      -i "$IP," \
                      ansible/jenkins-deploy.yml \
                      --syntax-check
                '''
            }
        }

        stage('CD - Deploy to AWS') {
            steps {
                sh '''
                    set -eu

                    IP=$(cat .deploy-host)
                    BACKEND=$(cat .backend-image)
                    FRONTEND=$(cat .frontend-image)

                    ansible-playbook \
                      -i "$IP," \
                      -u ubuntu \
                      --private-key "$HOME/.ssh/cropqueue-jenkins" \
                      ansible/jenkins-deploy.yml \
                      -e "backend_image=$BACKEND" \
                      -e "frontend_image=$FRONTEND"
                '''
            }
        }

        stage('CD - Health Check') {
            steps {
                sh '''
                    IP=$(cat .deploy-host)

                    ssh -i "$HOME/.ssh/cropqueue-jenkins" \
                      -o BatchMode=yes \
                      -o StrictHostKeyChecking=yes \
                      "ubuntu@$IP" \
                      'sudo -n bash /opt/cropqueue/cd/healthcheck.sh'
                '''
            }
        }
    }

    post {
        success {
            echo 'CropQueue CI/CD completed successfully!'
        }

        failure {
            echo 'Pipeline failed. Check the failed stage.'
        }
    }
}
