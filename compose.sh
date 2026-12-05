#!/usr/bin/env bash
set -euo pipefail

get_secret() {
    aws ssm get-parameter --name "/faq-bot/$1" --with-decryption \
        --query Parameter.Value --output text --region ap-southeast-2
}

POSTGRES_PASSWORD="$(get_secret POSTGRES_PASSWORD)"
SECRET_KEY="$(get_secret SECRET_KEY)"
export POSTGRES_PASSWORD SECRET_KEY

exec docker compose "$@"