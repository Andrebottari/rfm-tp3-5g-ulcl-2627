#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
if [[ -f "$ROOT/.env.local" ]]; then
  source "$ROOT/.env.local"
fi
: "${RFM_SSH_HOST:=127.0.0.1}" "${RFM_SSH_PORT:=2223}" "${RFM_SSH_USER:=lab}" "${RFM_SSH_KEY:=$HOME/.ssh/rfm-tp3}"
[[ "$RFM_SSH_PORT" =~ ^[0-9]+$ ]] || { echo 'RFM_SSH_PORT deve ser numérica.' >&2; exit 1; }
[[ -f "$RFM_SSH_KEY" ]] || { echo 'Chave SSH não encontrada. Gerar uma chave pessoal e configurar .env.local.' >&2; exit 1; }
exec ssh -o IdentitiesOnly=yes -o StrictHostKeyChecking=accept-new -i "$RFM_SSH_KEY" -p "$RFM_SSH_PORT" "$RFM_SSH_USER@$RFM_SSH_HOST" "$@"
