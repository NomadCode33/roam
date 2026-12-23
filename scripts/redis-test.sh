#!/usr/bin/env bash
set -euo pipefail
docker network create roam-test 2>/dev/null || true
docker rm -f roam-redis roam-srh 2>/dev/null || true
docker run -d --name roam-redis --network roam-test redis:7-alpine
docker run -d --name roam-srh --network roam-test -p 127.0.0.1:8079:80 \
  -e SRH_MODE=env -e SRH_TOKEN=local-test-token \
  -e SRH_CONNECTION_STRING=redis://roam-redis:6379 hiett/serverless-redis-http@sha256:5b0bb9239fce53abf87b2018a7a0deb9ec7bd900c5360738fe5fbeeb426f9150