#!/usr/bin/env bash
# Verifica prontidão; não compara registos, percursos ou regras antes/depois.
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
"$ROOT/scripts/lab.sh" check
count=$("$ROOT/scripts/lab.sh" compose ps --status running -q | wc -l)
[[ "$count" -eq 18 ]] || { echo "Esperados 18 contentores ativos; observados $count." >&2; exit 1; }
container=$("$ROOT/scripts/lab.sh" compose ps -q ueransim)
docker exec "$container" pgrep -x nr-ue >/dev/null || { echo 'Iniciar o UE antes do smoke test.' >&2; exit 1; }
docker exec "$container" grep -q 'Initial Registration is successful' /ueransim/ue-lab.log
docker exec "$container" grep -q 'PDU Session establishment is successful' /ueransim/ue-lab.log
if ! sudo -n true 2>/dev/null; then
  sudo -v
fi
pid=$(docker inspect -f '{{.State.Pid}}' "$container")
for n in 1 2 3; do
  response=$(sudo -n nsenter -t "$pid" -n curl --interface uesimtun0 --fail --silent --show-error --max-time 5 "http://10.100.200.20$n:8080/")
  [[ "$response" == "RFM-TP3 D$n" ]] || { echo "Resposta inesperada de D$n." >&2; exit 1; }
  echo "PASS: HTTP do UE para D$n."
done
sudo -n tcpdump -i br-free5gc -ddd 'sctp port 38412 or udp port 8805 or udp port 2152' >/dev/null
echo 'PASS: 18 contentores, registo, sessão PDU, destinos e filtro/permissão de captura.'
