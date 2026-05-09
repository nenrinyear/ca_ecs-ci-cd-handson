#!/usr/bin/env bash
set -euo pipefail

# APP_NAME="TODO: ${name}-cloud-native-hands-on とか)"
APP_NAME="${APP_NAME:-kanda-cloudnative-handson}"
ECR_REGISTRY="${ECR_REGISTRY:-280734291456.dkr.ecr.ap-northeast-1.amazonaws.com}"
CLUSTER_NAME="${CLUSTER_NAME:-kanda-ecs-cluster}"
SERVICE_NAME="${SERVICE_NAME:-kanda-ecs-task-service}"
ECR_AWS_REGION="${ECR_AWS_REGION:-ap-northeast-1}"
ECS_AWS_REGION="${ECS_AWS_REGION:-ap-northeast-3}"
DOCKER_PLATFORM="${DOCKER_PLATFORM:-linux/amd64}"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

require_command() {
  command -v "$1" >/dev/null 2>&1 || {
    echo "Error: $1 is required." >&2
    exit 1
  }
}

require_command aws
require_command docker
require_command ecs-deploy

if [[ -n "${IMAGE_TAG:-}" ]]; then
  TAG="$IMAGE_TAG"
elif [[ -n "${GITHUB_SHA:-}" ]]; then
  TAG="${GITHUB_SHA:0:7}"
else
  TAG="$(git -C "$SCRIPT_DIR" rev-parse --short HEAD)"
fi

PUSH_IMAGE_NAME="${ECR_REGISTRY}/${APP_NAME}:${TAG}"

# ECR push
aws ecr get-login-password --region "$ECR_AWS_REGION" | docker login --username AWS --password-stdin "$ECR_REGISTRY"

docker buildx create --name ecs-deploy-builder --use --bootstrap >/dev/null 2>&1 || docker buildx use ecs-deploy-builder
docker buildx build \
  --platform "$DOCKER_PLATFORM" \
  --tag "$PUSH_IMAGE_NAME" \
  --provenance=false \
  --push \
  "$SCRIPT_DIR"

# deploy
ecs-deploy -c "$CLUSTER_NAME" -n "$SERVICE_NAME" -i "$PUSH_IMAGE_NAME" -r "$ECS_AWS_REGION"
