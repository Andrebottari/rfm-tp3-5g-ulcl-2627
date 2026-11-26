# Preparar as operações do TP3

Cada secção pode ser usada separadamente numa instalação concluída segundo o [README](../README.md). Executar os comandos na **VM, na raiz do clone**, a menos que se indique o anfitrião. Não há resultados experimentais neste guia.

Os cinco YAMLs em `config/` são a referência versionada. Os contentores usam `.local/config/`; `.local/uecfg.yaml` contém o UE e as suas chaves locais. O assinante precisa de corresponder a esse UE. O nome do projeto Compose é `rfm-tp3`. Não executar ensaios simultâneos que reiniciem o mesmo SMF ou alterem a mesma configuração.

## O1 — Registo do UE

**Pré-requisitos:** todos os serviços do core e a gNB ativos, assinante criado, PFCP operacional. O UE pode estar parado; o arranque do UE desencadeia o registo. Não é necessário ter feito uma análise de O2/O3/O4.

1. Entrar na VM pelo `scripts/ssh.sh` do anfitrião, mudar para a pasta do clone e preparar o core:

   ```bash
   ./scripts/lab.sh up
   ./scripts/lab.sh compose ps -a
   docker logs --tail 100 ueransim
   ```

   Confirmar 18 `Up` e NG Setup concluído. Se a gNB não estiver ligada ao AMF, corrigir a prontidão antes de recolher resultados.

2. Num terminal da VM, abrir o log do AMF. Num segundo, preparar uma captura com nome próprio:

   ```bash
   ./scripts/lab.sh compose logs --tail 100 -f free5gc-amf
   ```

   ```bash
   mkdir -p .local/captures
   sudo tcpdump -i br-free5gc -nn -s0 -w .local/captures/o1-proprio.pcap 'sctp port 38412'
   ```

   A captura deve iniciar sem erros; fica em execução até Ctrl+C. O transporte NGAP/NAS passa por N2. Wireshark: `ngap` ou `nas-5gs`. NAS protegido pode não ser legível; os logs UE/AMF são complementares.

3. Noutro terminal, controlar apenas o telemóvel:

   ```bash
   ./scripts/lab.sh ue status
   ./scripts/lab.sh ue stop
   ./scripts/lab.sh ue start
   ./scripts/lab.sh ue logs
   ```

   `ue stop` não reinicia gNB/NFs. O log deve confirmar registo; se não confirmar, guardar o erro e consultar o diagnóstico de autenticação. As tentativas e a comparação pedidas no enunciado devem ser planeadas e realizadas pelo grupo; não existe um script que execute ou analise A/B automaticamente.

4. Parar a captura com Ctrl+C, guardar os logs escolhidos pelo grupo e identificar hora, origem e comando. Para terminar só este UE, usar `ue stop`; para terminar o laboratório, `lab.sh stop`. Se não alterou configuração, não há baseline a restaurar. Se alterou ficheiros de trabalho, usar o restauro descrito no README antes de outra operação.

## O2 — Sessão PDU e configuração dos UPFs

**Pré-requisitos:** core completo, gNB e assinante prontos. A sessão PDU requer registo do UE, mas isso não exige que a experiência formal O1 já tenha sido analisada. O arranque do UE configurado solicita uma sessão IPv4 no DNN `internet`.

Uma sessão PDU fornece conectividade de dados ao UE. O SMF instala regras **PDR** (identificar pacotes) e **FAR** (ação de encaminhamento) nos UPFs por PFCP. Um **TEID** identifica um túnel GTP-U. O grupo deve identificar as instâncias e relações que realmente observar; estes termos não constituem os resultados do ensaio.

1. Iniciar/verificar o cenário e os dois UPFs:

   ```bash
   ./scripts/lab.sh up
   ./scripts/lab.sh compose ps -a
   docker logs --tail 300 smf 2>&1 | grep -E 'Association.*Accepted|Heartbeat Response'
   ```

   Esperam-se associações ou heartbeats de ambos os UPFs. Se faltarem, verificar `smfcfg.yaml`, DNS Docker, módulos e logs antes de iniciar a sessão.

2. Preparar logs e captura **antes** do arranque da sessão, em terminais separados:

   ```bash
   ./scripts/lab.sh compose logs --tail 100 -f free5gc-smf free5gc-i-upf free5gc-psa-upf
   ```

   ```bash
   mkdir -p .local/captures
   sudo tcpdump -i br-free5gc -nn -s0 -w .local/captures/o2-proprio.pcap 'udp port 8805 or udp port 2152'
   ```

   PFCP/N4 usa UDP 8805; GTP-U/N3/N9 usa UDP 2152. No Wireshark, usar `pfcp` e `gtp`. Os dois tipos de interface são lógicos e podem estar no mesmo `eth0` Docker.

3. Iniciar o UE e confirmar a interface atribuída:

   ```bash
   ./scripts/lab.sh ue start
   ./scripts/lab.sh ue logs
   ./scripts/lab.sh ue status
   ```

   Se o UE já tinha uma sessão, o grupo decide quando a terminar e voltar a iniciar, preservando a evidência pretendida. O IP é dinâmico; obter o valor atual em `uesimtun0`.

4. As ferramentas instaladas permitem consultar as regras sem editar o kernel:

   ```bash
   docker exec i-upf ./gtp5g-tunnel list pdr
   docker exec i-upf ./gtp5g-tunnel list far
   docker exec psa-upf ./gtp5g-tunnel list pdr
   docker exec psa-upf ./gtp5g-tunnel list far
   ```

   Estes comandos devolvem o estado corrente. Escolher e correlacionar as regras constitui a análise de O2, a realizar pelo grupo. Ficheiros relevantes: `.local/config/smfcfg.yaml`, os dois `upfcfg-*.yaml` e `uerouting.yaml`.

5. Terminar capturas com Ctrl+C, guardar os ficheiros escolhidos e parar o UE ou todo o cenário conforme a próxima atividade. Não é necessário eliminar sessões persistidas ou a base de dados para terminar. Para restauro, seguir a sequência do README; uma alteração de SMF exige renovar a sessão UE quando necessário.

## O3 — Tráfego e encaminhamento ULCL

**Pré-requisitos:** core/gNB, ambos os UPFs e UE com registo e sessão PDU funcionais, além dos três destinos HTTP. A dependência técnica é uma sessão de dados funcional; não é obrigatório já ter escrito a análise de O1/O2.

1. Verificar o cenário:

   ```bash
   ./scripts/lab.sh up
   ./scripts/lab.sh ue start
   ./scripts/lab.sh ue status
   ./scripts/lab.sh compose ps -a
   grep -A3 specificPath .local/config/uerouting.yaml
   ```

   Consultar os endereços em `config/compose.yaml`: D1 `10.100.200.201`, D2 `.202`, D3 `.203`, todos na porta 8080. Esta é a configuração, não a prova do percurso observado.

2. Na VM, verificar primeiro o serviço de destino:

   ```bash
   curl --fail http://10.100.200.201:8080/
   ```

   Adaptar o endereço ao destino pretendido. Esse pedido vem da VM e não prova conectividade do UE. Para gerar tráfego pelo UE, o comando abaixo usa o seu namespace e obriga a utilização de `uesimtun0`:

   ```bash
   pid=$(docker inspect -f '{{.State.Pid}}' ueransim)
   sudo nsenter -t "$pid" -n curl --interface uesimtun0 --fail --max-time 5 http://10.100.200.201:8080/
   ```

   Escolher os destinos e a sequência da experiência em grupo. Para ICMP, está disponível `docker exec ueransim ping -I uesimtun0 -c 3 ENDERECO`. Não assumir o resultado de uma política apenas porque o YAML a contém.

3. Preparar capturas individuais em terminais separados. O comando é o mesmo, substituindo o contentor e o nome do ficheiro para não os sobrescrever:

   ```bash
   mkdir -p .local/captures
   pid=$(docker inspect -f '{{.State.Pid}}' i-upf)
   sudo nsenter -t "$pid" -n tcpdump -i eth0 -nn -s0 -w .local/captures/i-upf-proprio.pcap 'udp port 2152 or tcp port 8080 or icmp'
   ```

   Repetir, quando necessário, para `psa-upf` e `ueransim`. Em N6 procurar o tráfego IP/HTTP; em N3/N9 procurar GTP-U e os pares de endereços atuais. O grupo escolhe os filtros e realiza a comparação formal; nenhum resultado comparativo é fornecido neste repositório.

4. Usar Ctrl+C para terminar capturas, recuperar os ficheiros por SCP conforme o README e guardar a configuração de referência escolhida para O4. Parar o UE com `ue stop` se necessário. Se a configuração não foi alterada, o baseline permanece intacto.

## O4 — Preparar uma alteração e o restauro

**Pré-requisitos:** todos os componentes de O3 e uma referência de O3 **recolhida pelo próprio grupo**. A mudança é global ao SMF desta VM; combinar o momento com os restantes membros.

1. Confirmar o estado e guardar a configuração de trabalho com um nome único:

   ```bash
   ./scripts/lab.sh compose ps -a
   ./scripts/lab.sh ue status
   mkdir -p .local/backups
   cp .local/config/uerouting.yaml ".local/backups/uerouting-$(date -u +%Y%m%dT%H%M%SZ).yaml"
   ```

   Os backups devem existir e ser legíveis antes da edição. Não publicar dados, capturas ou chaves no repositório partilhado.

2. O ficheiro a editar na experiência é `.local/config/uerouting.yaml`, campo `specificPath[].dest`. O grupo escolhe um prefixo coerente e acessível e modifica apenas o campo pedido no enunciado. Não editar `deps/`, `config/` ou K/OPc para esse teste. Este guia não efetua a alteração nem escolhe o seu resultado.

3. Após uma alteração decidida pelo grupo, validar e reaplicar o SMF; a edição isolada não reprograma uma sessão existente:

   ```bash
   ./scripts/lab.sh compose config --quiet
   ./scripts/lab.sh ue stop
   ./scripts/lab.sh compose restart free5gc-smf
   docker logs --tail 200 smf
   ./scripts/lab.sh ue start
   ./scripts/lab.sh ue logs
   ```

   `compose config` valida o Compose, não toda a semântica do YAML montado; os logs do SMF devem confirmar o carregamento e a associação PFCP. Configurações inválidas podem fazer o processo sair: restaurar o backup e consultar o erro. O grupo confirma que a nova regra foi instalada e realiza as capturas/testes antes/depois, sem presumir o efeito.

4. Para restaurar o baseline publicado, preservando a cópia anterior dos YAMLs e as chaves do UE:

   ```bash
   ./scripts/lab.sh ue stop
   python3 scripts/prepare.py --restore
   ./scripts/lab.sh compose restart free5gc-smf
   ./scripts/lab.sh ue start
   ./scripts/lab.sh check
   ```

   Conferir as configurações restauradas com `diff -u config/uerouting.yaml .local/config/uerouting.yaml` (sem saída significa igualdade). Confirmar registo e sessão PDU nos logs. Se também alterou outro componente, reiniciá-lo ou parar/iniciar o cenário completo. A base de dados e os backups são mantidos.
