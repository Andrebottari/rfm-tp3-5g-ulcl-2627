#!/usr/bin/env python3
"""Prepara o estado local sem alterar as dependências ou substituir segredos existentes."""
import argparse
import datetime
import json
from pathlib import Path
import secrets
import shutil
import subprocess

ROOT = Path(__file__).resolve().parent.parent
BASELINE = ("amfcfg.yaml", "smfcfg.yaml", "upfcfg-i-upf.yaml", "upfcfg-psa-upf.yaml", "uerouting.yaml")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--restore", action="store_true", help="Arquivar e restaurar apenas as configurações operacionais")
    args = parser.parse_args()
    versions = json.loads((ROOT / "versions.lock.json").read_text())
    for name, dependency in versions["git"].items():
        directory = ROOT / "deps" / name
        try:
            commit = subprocess.check_output(["git", "-C", str(directory), "rev-parse", "HEAD"], text=True).strip()
        except subprocess.CalledProcessError as error:
            raise SystemExit("Inicializar dependências: git submodule update --init --recursive") from error
        if commit != dependency["commit"]:
            raise SystemExit(f"Commit inesperado em {name}; restaurar a revisão fixada pelo repositório.")
    local = ROOT / ".local"
    local.mkdir(mode=0o700, exist_ok=True)
    local.chmod(0o700)
    config = local / "config"
    config.mkdir(exist_ok=True)
    stamp = datetime.datetime.now(datetime.timezone.utc).strftime("%Y%m%dT%H%M%S%fZ")
    for name in BASELINE:
        destination = config / name
        if destination.exists() and args.restore:
            backup = local / "backups" / stamp
            backup.mkdir(parents=True, exist_ok=True)
            shutil.copy2(destination, backup / name)
        if args.restore or not destination.exists():
            shutil.copy2(ROOT / "config" / name, destination)
    cert = local / "cert"
    if not cert.exists():
        # Certificados de demonstração upstream; o NRF atualiza o seu certificado em execução.
        shutil.copytree(ROOT / "deps/free5gc-compose/cert", cert)
    ue = local / "uecfg.yaml"
    if not ue.exists():
        template = (ROOT / "config/uecfg.example.yaml").read_text()
        ue.write_text(template.replace("__KEY__", secrets.token_hex(16)).replace("__OPC__", secrets.token_hex(16)))
        ue.chmod(0o600)
    print("Estado local pronto em .local/. Chaves UE existentes preservadas.")
    if args.restore:
        print(f"Configuração restaurada; cópia anterior em .local/backups/{stamp}/. Reiniciar SMF e sessão UE quando necessário.")


if __name__ == "__main__":
    main()
