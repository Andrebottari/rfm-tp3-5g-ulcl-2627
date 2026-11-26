#!/usr/bin/env python3
"""Cria um assinante de demonstração coerente com o UE local, sem imprimir chaves."""
import argparse
import getpass
import json
from pathlib import Path
import urllib.error
import urllib.request
import yaml

ROOT = Path(__file__).resolve().parent.parent


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--url", default="http://127.0.0.1:5000", help="URL da WebUI vista da máquina que executa o comando")
    parser.add_argument("--user", default="admin")
    args = parser.parse_args()
    ue = yaml.safe_load((ROOT / ".local/uecfg.yaml").read_text())
    password = getpass.getpass("Senha da WebUI: ")

    def api(path, data=None, token=None):
        headers = {"Content-Type": "application/json"}
        if token:
            headers["Token"] = token
        request = urllib.request.Request(args.url.rstrip("/") + "/api" + path,
            data=None if data is None else json.dumps(data).encode(), headers=headers)
        with urllib.request.urlopen(request, timeout=20) as response:
            body = response.read()
            return json.loads(body) if body else {}

    try:
        token = api("/login", {"username": args.user, "password": password})["access_token"]
        supi = ue["supi"]
        plmn = str(ue["mcc"]) + str(ue["mnc"])
        if any(s.get("ueId") == supi for s in api("/subscriber", token=token)):
            existing = api("/subscriber/" + supi + "/" + plmn, token=token)
            auth = existing["AuthenticationSubscription"]
            if auth["permanentKey"]["permanentKeyValue"] != ue["key"] or auth.get("opc", {}).get("opcValue") != ue["op"]:
                raise SystemExit("Assinante existente com chaves diferentes. Recuperar o UE local correspondente ou corrigir conscientemente o perfil na WebUI; a base de dados foi preservada.")
            print("Assinante existente e coerente; nenhum dado foi alterado.")
            return
        sample = api("/sample", token=token)
        sample.update(ueId=supi, plmnID=plmn)
        auth = sample["AuthenticationSubscription"]
        auth["authenticationManagementField"] = ue["amf"]
        auth["authenticationMethod"] = "5G_AKA"
        auth["permanentKey"]["permanentKeyValue"] = ue["key"]
        auth["opc"]["opcValue"] = ue["op"]
        auth.pop("milenage", None)
        auth["sequenceNumber"] = "000000000020"
        sample["ChargingDatas"] = [
            {"snssai": "01" + sd, "dnn": "", "filter": "", "chargingMethod": "Offline", "quota": "100000", "unitCost": "1"}
            for sd in ("010203", "112233")
        ]
        sample["AccessAndMobilitySubscriptionData"]["gpsis"] = ["msisdn-0900000026"]
        api("/subscriber/" + supi + "/" + plmn, sample, token)
        print(f"Assinante de laboratório criado: {supi}, PLMN {plmn}. Nenhuma chave foi impressa.")
    except urllib.error.HTTPError as error:
        raise SystemExit(f"WebUI devolveu HTTP {error.code}; verificar URL, login e logs, sem recriar a base de dados.") from error
    except urllib.error.URLError as error:
        raise SystemExit("WebUI inacessível; verificar contentor e URL/porta.") from error


if __name__ == "__main__":
    main()
