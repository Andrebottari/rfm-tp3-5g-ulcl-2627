#!/usr/bin/env bash
# Atalhos transparentes para o Compose e o ciclo de vida do UE; executar na VM.
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
compose() {
  docker compose --project-name rfm-tp3 -f "$ROOT/deps/free5gc-compose/docker-compose-ulcl.yaml" -f "$ROOT/config/compose.yaml" "$@"
}
archive_ue_log() {
  local container=$1
  if docker exec "$container" test -f /ueransim/ue-lab.log; then
    mkdir -p "$ROOT/.local/logs"
    docker exec "$container" cat /ueransim/ue-lab.log > "$ROOT/.local/logs/ue-$(date -u +%Y%m%dT%H%M%S%NZ).log"
  fi
}
check() {
  docker info --format 'Docker {{.ServerVersion}}'
  [[ "$(cat /sys/module/gtp5g/version 2>/dev/null)" == 0.9.14 ]] || { echo 'Carregar gtp5g v0.9.14 no kernel validado.' >&2; return 1; }
  [[ -c /dev/net/tun ]] || { echo '/dev/net/tun indisponível.' >&2; return 1; }
  [[ "$(cat /proc/sys/net/ipv4/ip_forward)" == 1 ]] || { echo 'Ativar net.ipv4.ip_forward=1.' >&2; return 1; }
  [[ -f "$ROOT/.local/uecfg.yaml" ]] || { echo 'Executar python3 scripts/prepare.py.' >&2; return 1; }
  compose config --quiet
  echo 'Dependências de execução e Compose: OK.'
}
command=${1:-help}
shift || true
case "$command" in
  compose) compose "$@" ;;
  check) check ;;
  up) check; compose up -d --pull never; compose ps -a ;;
  stop)
    container=$(compose ps -q ueransim)
    if [[ -n "$container" ]]; then archive_ue_log "$container"; fi
    compose stop --timeout 20
    ;;
  ue)
    action=${1:-status}
    container=$(compose ps -q ueransim)
    [[ -n "$container" ]] || { echo 'Iniciar primeiro os serviços/gNB com lab.sh up.' >&2; exit 1; }
    case "$action" in
      start)
        if docker exec "$container" pgrep -x nr-ue >/dev/null; then echo 'UE já está em execução.'; exit 0; fi
        archive_ue_log "$container"
        docker exec -d "$container" sh -c 'exec ./nr-ue -c config/uecfg.yaml > /ueransim/ue-lab.log 2>&1'
        echo 'Processo UE iniciado; verificar registo no log com lab.sh ue logs.'
        ;;
      stop)
        if docker exec "$container" pgrep -x nr-ue >/dev/null; then
          docker exec "$container" pkill -INT -x nr-ue
          for attempt in {1..20}; do
            if ! docker exec "$container" pgrep -x nr-ue >/dev/null; then archive_ue_log "$container"; exit 0; fi
            sleep 0.5
          done
          echo 'O UE não terminou com SIGINT; consultar os processos antes de prosseguir.' >&2
          exit 1
        fi
        echo 'UE já está parado.'
        ;;
      status) docker exec "$container" ip -4 -br addr; docker exec "$container" pgrep -a -x nr-ue ;;
      logs) docker exec "$container" tail -50 /ueransim/ue-lab.log ;;
      *) echo 'Utilizar: lab.sh ue start|stop|status|logs' >&2; exit 2 ;;
    esac
    ;;
  *) echo 'Utilizar: lab.sh check|up|stop|compose <argumentos>|ue start|stop|status|logs'; exit 2 ;;
esac
