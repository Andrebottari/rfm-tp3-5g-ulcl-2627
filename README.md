# RFM TP3 — laboratório 5G SA com ULCL (2026/2027)

Este repositório prepara uma rede 5G simulada para o grupo realizar o TP3. Contém a infraestrutura e instruções de utilização. Os registos comparativos, a análise das sessões e dos percursos, a alteração experimental de regras e o relatório académico ficam a cargo do grupo.

O **free5GC** implementa o core: o AMF gere o registo e o controlo de mobilidade; o SMF gere as sessões de dados e programa os UPFs por PFCP. O **UERANSIM** simula o telemóvel (UE) e a estação base (gNB). O I-UPF classifica o tráfego ULCL: o percurso predefinido segue para o PSA-UPF; o destino configurado em `specificPath` tem saída no I-UPF. D1/D2/D3 são servidores HTTP locais para que os ensaios não dependam da Internet.

```mermaid
flowchart LR
    UE[UE simulado] --- gNB[gNB simulada]
    gNB -->|N2 / NGAP| AMF
    AMF --- SMF
    SMF -. N4 / PFCP .-> I[I-UPF / ULCL]
    SMF -. N4 / PFCP .-> P[PSA-UPF]
    gNB -->|N3 / GTP-U| I
    I -->|N9 / GTP-U| P
    P -->|N6| D1[D1 e D3: HTTP local]
    I -->|N6 / specificPath| D2[D2: HTTP local]
```

O desenho mostra a **configuração de referência**, não uma conclusão experimental. O baseline contém 18 contentores e um UE, com PLMN `20893`, DNN `internet`, SST `1`/SD `010203` e SUPI de demonstração `imsi-208930026110001`.

## Requisitos e compatibilidade

A instalação validada usa **amd64, Ubuntu Server 22.04.5 e kernel 5.15.0-204-generic** dentro da VM. Não está validada a compilação deste módulo no kernel 7.0 do anfitrião, nem a utilização em ARM, Windows/macOS ou outros kernels convidados.

| Recurso | Configuração testada | Recomendação / limite da validação |
|---|---|---|
| VM | 4 CPUs, 4 GiB RAM, disco dinâmico 30 GiB | Este é o menor tamanho testado; não foi medido um mínimo inferior |
| Anfitrião | Ubuntu 26.04.1 amd64, cerca de 15 GiB RAM | Recomenda-se 16 GiB e virtualização Intel VT-x/AMD-V ativa; estimativa, não mínimo medido |
| Espaço físico | Cerca de 9 GiB usados pela VM inicial | Reservar pelo menos 20 GiB livres para VM, imagens e capturas; disco virtual de 30 GiB pode crescer |
| Rede | NAT, SSH `127.0.0.1:2223`, WebUI `127.0.0.1:15000` | As portas são locais ao computador anfitrião; não expõem o laboratório aos outros computadores |

### Dependências

As revisões e pacotes observados estão em [versions.lock.json](versions.lock.json). As imagens executáveis estão fixadas por **digest** em [config/compose.yaml](config/compose.yaml), incluindo a imagem que upstream chama `ueransim:latest`. O `compose pull` obtém esses conteúdos imutáveis; o arranque normal não faz downloads.

| Dependência | Versão validada | Função / instalação | Verificação | Necessária? |
|---|---|---|---|---|
| SO anfitrião | Ubuntu 26.04.1 amd64 | Executar VirtualBox e ferramentas; instalação no computador | `cat /etc/os-release` | Um anfitrião de virtualização; só este foi testado |
| VirtualBox / VBoxManage | 7.2.16r174877 | VM; pacote oficial correspondente ao anfitrião | `VBoxManage --version` | Para o percurso com VM; dispensável em Linux compatível dedicado |
| Ubuntu convidado | Server 22.04.5 amd64 | ISO oficial, instalação descrita abaixo | `cat /etc/os-release` | Sim, para repetir a configuração testada |
| Kernel / headers | 5.15.0-204-generic, pacote 5.15.0-204.214 | API do módulo; APT | `uname -r` | Sim |
| Docker Engine | 29.1.3, pacote `29.1.3-0ubuntu3~22.04.2` | Contentores; APT na VM | `docker version` | Sim |
| Docker Compose | 2.40.3, pacote `2.40.3+ds1-0ubuntu1~22.04.1` | Orquestração; APT na VM | `docker compose version` | Sim |
| free5GC / Compose | NFs v4.1.0; Compose commit `af9bb2f` | Imagens por digest e submódulo Git | `git -C deps/free5gc-compose rev-parse HEAD` | Sim |
| UERANSIM | 3.3.0, digest fixado | UE/gNB; imagem Docker | `docker exec ueransim ./nr-ue --version` | Sim |
| gtp5g | v0.9.14, commit `3b9166f` | Encaminhamento UPF; compilar e instalar o submódulo | `cat /sys/module/gtp5g/version` | Sim |
| TUN e SCTP | Integrados/disponíveis no kernel validado | Interfaces UE e transporte gNB; módulos Linux | `test -c /dev/net/tun`; `lsmod \| grep sctp` | Sim |
| MongoDB | Tag 4.4, binário 4.4.30, digest fixado | Persistência; contentor `db` | `docker exec mongodb mongod --version` | Sim |
| BusyBox | 1.37.0, digest fixado | Três servidores HTTP; contentores | `docker exec rfm-tp3-destino-d1-1 busybox --help` | Sim, para os destinos locais |
| Git | 2.34.1 na VM; 2.56.1 no anfitrião | Clonar e fixar dependências; APT | `git --version` | Sim |
| OpenSSH | 8.9p1 na VM; 10.2p1 no anfitrião | Acesso remoto e cópia; APT | `ssh -V` | Para o percurso SSH |
| Bash e coreutils | 5.1.16 / 8.32 no Ubuntu validado | Scripts, `date`, `dirname`, `grep`; sistema base | `bash --version` | Sim |
| build-essential / GCC / make / libmnl-dev | 12.9ubuntu3 / GCC 11.4.0 / make 4.3 / 1.0.4 | Compilar gtp5g; APT | `gcc --version`; `make --version` | Na primeira instalação |
| Python / PyYAML | Python 3.10.12; PyYAML 5.4.1 na VM | Preparação e assinante; APT | `python3 --version`; `python3 -c 'import yaml; print(yaml.__version__)'` | Sim |
| curl / iproute2 / util-linux | curl 7.81.0; ferramentas do Ubuntu validado | HTTP, `ip`, `ss`, `nsenter`; APT/sistema | `curl --version`; `command -v ip ss nsenter` | Sim para diagnóstico/smoke |
| tcpdump / libpcap | 4.99.1 / 1.10.1 | Captura na VM; APT | `tcpdump --version` | Sim para capturas |
| Wireshark | 4.6.4 no anfitrião | Inspeção gráfica de capturas; APT | `wireshark --version` | Uma ferramenta de inspeção; TShark pode ser alternativa |
| OpenSSL | 3.0.2 na VM | Suporte TLS/certificados; APT | `openssl version` | Dependência de suporte |

O README upstream menciona gtp5g v0.9.5. O laboratório mantém v0.9.14 porque a versão antiga falhou no retorno N9; não foi alterada a versão v4.1.0 do Compose/NFs. Os certificados de demonstração upstream são copiados para estado local e não servem para produção. As chaves de autenticação do UE são geradas por instalação e nunca entram no Git.

## Clonar e conhecer o projeto

**No anfitrião, uma vez**, instalar Git/SSH e, se for analisar capturas, Wireshark. Em Ubuntu:

```bash
sudo apt-get update
sudo apt-get install git openssh-client curl wireshark
```

Estes pacotes permitem obter o código, entrar na VM e ler capturas. Confirmar com `git --version`, `ssh -V` e `wireshark --version`; se o APT não encontrar um pacote, confirmar a distribuição e os repositórios, sem substituir a versão do SO da VM.

Instalar VirtualBox **7.2.16** pelo [distribuidor oficial](https://download.virtualbox.org/virtualbox/7.2.16/), escolhendo o pacote para o anfitrião. No Ubuntu 26.04 amd64 testado, depois de descarregar o `.deb` correspondente:

```bash
sudo apt-get install ./virtualbox-7.2_7.2.16-174877~Ubuntu~resolute_amd64.deb
VBoxManage --version
```

A saída esperada é `7.2.16r174877`. Para outro anfitrião, seguir o instalador oficial correspondente: essa combinação não foi testada aqui. Se falhar o carregamento do driver, consultar [diagnóstico](docs/troubleshooting.md); não desinstalar módulos do computador por tentativa.

Obter o projeto e as revisões Git fixadas:

```bash
git clone --recurse-submodules https://github.com/Andrebottari/rfm-tp3-5g-ulcl-2627.git
cd rfm-tp3-5g-ulcl-2627
git submodule status
cp .env.example .env.local
```

Os dois submódulos devem começar por `af9bb2f` e `3b9166f`, sem `-` inicial. Se faltarem, executar `git submodule update --init --recursive`. Editar `.env.local` com o nome da VM, utilizador e chave **próprios**. Esse ficheiro é ignorado pelo Git. Os executáveis já têm permissões no repositório; se uma cópia externa as perder, usar `chmod +x scripts/*.sh scripts/*.py`.

| Caminho | Finalidade |
|---|---|
| `config/` | Baseline não secreto, imagens fixadas e respostas dos três destinos |
| `deps/` | Submódulos upstream; não editar para realizar experiências |
| `scripts/prepare.py` | Criar estado local ou restaurar configurações com backup |
| `scripts/lab.sh` | Atalhos para Compose e ciclo de vida do UE |
| `scripts/subscriber.py` | Criar/verificar assinante compatível com o UE local |
| `scripts/ssh.sh` | Acesso à VM com a configuração pessoal |
| `scripts/smoke.sh` | Verificação mínima de prontidão, sem análises académicas |
| `docs/` | Preparação independente de O1–O4, diagnóstico e validação |
| `.local/` | Estado gerado: configuração de trabalho, chaves, certificados, logs e backups; não publicado |

## Primeira instalação

Executar esta secção numa VM nova. Numa instalação já funcional, usar apenas [arranque normal](#arranque-normal), sem reinstalar dependências.

### 1. Criar a VM — anfitrião

Descarregar a [ISO oficial Ubuntu Server 22.04.5 amd64](https://releases.ubuntu.com/22.04.5/). Guardar a ISO fora do Git e atribuir o seu caminho à variável `ISO`. A soma validada, publicada também pelo Ubuntu, é:

```text
9bc6028870aef3f74f4e16b900008179e78b130e6b0b9a140635434a46aa98b0
```

Verificar antes de instalar; uma soma diferente exige confirmar o ficheiro e a origem.

```bash
ISO="$HOME/Downloads/ubuntu-22.04.5-live-server-amd64.iso"
sha256sum "$ISO"
source .env.local
mkdir -p .local/vm
chmod 700 .local
VBoxManage createvm --name "$RFM_VM_NAME" --ostype Ubuntu22_64 --basefolder "$PWD/.local/vm" --register
VBoxManage modifyvm "$RFM_VM_NAME" --memory 4096 --cpus 4 --nic1 nat --graphicscontroller vmsvga --vram 16 --boot1 disk --boot2 dvd
VBoxManage modifyvm "$RFM_VM_NAME" --natpf1 "ssh,tcp,127.0.0.1,$RFM_SSH_PORT,,22" --natpf1 "webui,tcp,127.0.0.1,$RFM_WEBUI_PORT,,5000"
VBoxManage createmedium disk --filename "$PWD/.local/vm/$RFM_VM_NAME/system.vdi" --size 30720 --format VDI
VBoxManage storagectl "$RFM_VM_NAME" --name SATA --add sata --controller IntelAhci
VBoxManage storageattach "$RFM_VM_NAME" --storagectl SATA --port 0 --device 0 --type hdd --medium "$PWD/.local/vm/$RFM_VM_NAME/system.vdi"
VBoxManage storageattach "$RFM_VM_NAME" --storagectl SATA --port 1 --device 0 --type dvddrive --medium "$ISO"
VBoxManage startvm "$RFM_VM_NAME" --type gui
```

Os comandos criam um disco **dinâmico**, reservam RAM/CPUs e encaminham SSH/WebUI apenas para o anfitrião. A VM deve aparecer no VirtualBox e abrir o instalador. Não executar `createvm` sobre uma VM existente; escolher outro nome/portas para uma segunda instalação. Se houver conflito de portas ou recursos, parar e consultar o diagnóstico.

No instalador, escolher Ubuntu Server sem ambiente gráfico, kernel **GA** (não HWE), rede DHCP, utilizador próprio com sudo e **OpenSSH Server**. Escolher uma senha pessoal para esse utilizador; permitir login por senha apenas para configurar a chave se não a importar no instalador. Não instalar Docker pelo menu de snaps. Após instalar, desligar normalmente e ejetar a ISO:

```bash
VBoxManage storageattach "$RFM_VM_NAME" --storagectl SATA --port 1 --device 0 --type dvddrive --medium none
VBoxManage startvm "$RFM_VM_NAME" --type headless
```

A VM deve arrancar pelo disco. Esperar cerca de 30–60 segundos antes de entrar por SSH.

### 2. Configurar uma chave pessoal — anfitrião

Com o utilizador/porta definidos em `.env.local`, criar e instalar a chave pública. Se o ficheiro já existir, escolher outro nome; não substituir uma chave pessoal.

```bash
source .env.local
mkdir -p "$HOME/.ssh"
chmod 700 "$HOME/.ssh"
ssh-keygen -t ed25519 -f "$RFM_SSH_KEY" -C rfm-tp3
ssh-copy-id -i "$RFM_SSH_KEY.pub" -p "$RFM_SSH_PORT" "$RFM_SSH_USER@$RFM_SSH_HOST"
./scripts/ssh.sh
```

`ssh-keygen` permite definir uma passphrase. `ssh-copy-id` pede a senha da conta da VM e copia apenas a chave pública. A última linha deve abrir o terminal da VM. Se der `Permission denied`, verificar utilizador, porta e chave conforme o [guia](docs/troubleshooting.md). A chave privada permanece no computador do seu titular.

### 3. Confirmar o kernel e instalar dependências — VM

No terminal da VM, verificar primeiro:

```bash
cat /etc/os-release
uname -r
sudo apt-get update
```

O SO deve ser 22.04.5. Para repetir a versão exata, instalar a imagem e os headers validados (se já forem os ativos, não é preciso reinstalar):

```bash
sudo apt-get install linux-image-5.15.0-204-generic=5.15.0-204.214 linux-headers-5.15.0-204-generic=5.15.0-204.214
sudo reboot
```

Entrar novamente por SSH e confirmar `uname -r`. Se houver um kernel mais recente selecionado, arrancar o 5.15.0-204-generic pelo GRUB antes de compilar o módulo. Se o APT já não disponibilizar essa revisão, não se pode afirmar reprodução exata com outra versão; registar a limitação e validar a alternativa em conjunto.

Instalar as ferramentas e as versões fixadas do Docker:

```bash
sudo apt-get install \
  git=1:2.34.1-1ubuntu1.18 openssh-server=1:8.9p1-3ubuntu0.18 build-essential=12.9ubuntu3 \
  gcc=4:11.2.0-1ubuntu1 gcc-11=11.4.0-1ubuntu1~22.04.3 make=4.3-4.1build1 \
  libmnl-dev=1.0.4-3build2 curl=7.81.0-1ubuntu1.30 python3=3.10.6-1~22.04.1 \
  python3.10=3.10.12-1~22.04.18 python3-yaml=5.4.1-1ubuntu1 tcpdump=4.99.1-3ubuntu0.2 \
  openssl=3.0.2-0ubuntu1.30 iproute2=5.15.0-1ubuntu2 util-linux=2.37.2-4ubuntu3.6 \
  bash=5.1-6ubuntu1.1 coreutils=8.32-4.1ubuntu1.4
sudo apt-get install docker.io=29.1.3-0ubuntu3~22.04.2 docker-compose-v2=2.40.3+ds1-0ubuntu1~22.04.1
sudo apt-mark hold docker.io docker-compose-v2 linux-generic linux-image-generic linux-headers-generic linux-image-5.15.0-204-generic linux-headers-5.15.0-204-generic
sudo systemctl enable --now docker
sudo usermod -aG docker "$USER"
exit
```

O APT deve terminar sem erros. Sair e voltar a entrar por SSH aplica o grupo `docker`; isso evita executar o laboratório como root. Confirmar `docker info` e `docker compose version`. O `apt-mark hold` mantém Docker e a linha/revisão do kernel escolhidos durante o trabalho; conferir com `apt-mark showhold` e rever qualquer atualização em grupo. As dependências diretas são instaladas nas revisões do manifesto; as dependências transitivas continuam a ser resolvidas pelo arquivo Ubuntu. Transições futuras do arquivo Ubuntu podem exigir nova validação. Não é executado um upgrade geral do sistema.

### 4. Obter o código e instalar gtp5g — VM

Clonar **também dentro da VM**; a cópia do anfitrião não é automaticamente partilhada. Usar uma pasta sem espaços no caminho da compilação do módulo:

```bash
cd "$HOME"
git clone --recurse-submodules https://github.com/Andrebottari/rfm-tp3-5g-ulcl-2627.git
cd rfm-tp3-5g-ulcl-2627
git submodule status
make -C deps/gtp5g -j2
sudo make -C deps/gtp5g install
cat /sys/module/gtp5g/version
```

O resultado deve ser `0.9.14`. O `make install` instala o módulo para o kernel atual e configura o carregamento no arranque. Se a compilação falhar, guardar o erro e confirmar kernel/headers; não desativar erros do compilador para forçar a instalação. Nenhum UPF deve estar ativo durante uma substituição do módulo.

Preparar TUN, encaminhamento persistente, configurações de trabalho e as imagens:

```bash
sudo modprobe tun
printf 'net.ipv4.ip_forward=1\n' | sudo tee /etc/sysctl.d/90-rfm-tp3.conf
sudo sysctl --system
python3 scripts/prepare.py
./scripts/lab.sh compose config --quiet
./scripts/lab.sh compose pull
```

`prepare.py` confere os commits e cria `.local/config`, `.local/cert` e `.local/uecfg.yaml`. As chaves do UE são aleatórias e reutilizadas nas próximas utilizações; não apagar esse ficheiro mantendo o assinante na base de dados. O Compose deve validar sem erro e descarregar apenas os digests fixados. O aviso upstream sobre `version` obsoleto não impede o arranque.

### 5. Iniciar core/gNB e criar o assinante — VM

```bash
./scripts/lab.sh up
./scripts/lab.sh compose ps -a
curl --fail --silent http://127.0.0.1:5000/ >/dev/null && echo WebUI_OK
python3 scripts/subscriber.py
```

Os 18 contentores devem aparecer como `Up`. A verificação HTTP deve mostrar `WebUI_OK`; se a inicialização ainda estiver em curso, aguardar alguns segundos e repeti-la antes de continuar. O último comando pede a senha da WebUI e cria um perfil compatível com o UE local: SUPI/PLMN do baseline, DNN `internet`, slices correspondentes e charging Offline. Numa base **nova de demonstração**, upstream usa o utilizador `admin` e a senha pública inicial `free5gc`; essa não é uma senha pessoal do projeto. Alterar o acesso pela WebUI se o ambiente for partilhado. O script não imprime nem publica K/OPc e não sobrescreve silenciosamente um assinante existente.

O Compose cria automaticamente a rede `privnet`/bridge `br-free5gc`, o volume MongoDB e os servidores HTTP D1 `.201`, D2 `.202`, D3 `.203` na rede `10.100.200.0/24`, porta 8080. Não criar redes ou assinantes manualmente com valores diferentes. No anfitrião, abrir <http://127.0.0.1:15000> e confirmar que o assinante está listado.

Por fim:

```bash
./scripts/lab.sh ue start
./scripts/lab.sh ue logs
./scripts/lab.sh ue status
./scripts/smoke.sh
```

Esperam-se registo e sessão PDU bem-sucedidos e a interface `uesimtun0` com IP atribuído. O smoke test pede sudo para aceder ao namespace UE, faz um GET por destino e valida o filtro de captura. Deve terminar com `PASS`; não compara A/B nem os percursos. Se falhar, consultar o erro específico e os logs antes de reiniciar serviços ou alterar o assinante.

## Arranque normal

As seguintes etapas são independentes e não reinstalam nada.

| Etapa e onde executar | Comando | Resultado / ação se falhar |
|---|---|---|
| 1. Anfitrião: ligar VM desligada | `source .env.local`; `VBoxManage startvm "$RFM_VM_NAME" --type headless` | VM a correr; esperar o arranque. Não repetir se já ligada |
| 2. Anfitrião: entrar | `./scripts/ssh.sh` | Terminal da VM; se recusar, verificar a chave e a porta |
| 3. VM: iniciar Docker | `sudo systemctl start docker`; `docker info` | Daemon disponível; `systemctl status docker` mostra a causa de uma falha |
| 4. VM: carregar UPF | `sudo modprobe gtp5g`; `cat /sys/module/gtp5g/version` | `0.9.14`; se ausente, confirmar o kernel instalado |
| 5. VM: TUN | `sudo modprobe tun`; `test -c /dev/net/tun && echo OK` | `OK`; no kernel validado TUN é integrado |
| 6. VM: encaminhamento | `sudo sysctl -w net.ipv4.ip_forward=1`; `sysctl net.ipv4.ip_forward` | Valor `1`; a configuração persistente foi criada na instalação |
| 7. VM, raiz do clone: core/gNB | `./scripts/lab.sh up` | 18 contentores iniciados, sem pull automático |
| 8. VM: conferir | `./scripts/lab.sh compose ps -a` | Todos `Up`; para `Exited`, consultar o log do serviço |
| 9. VM: sinais de prontidão | `docker logs --tail 200 ueransim`; `docker logs --tail 200 smf` | NG Setup bem-sucedido e PFCP com ambos os UPFs; esperar a inicialização antes do UE |
| 10. Anfitrião: WebUI | Abrir `http://127.0.0.1:15000` | Login e assinante disponíveis; não é necessário recriá-lo |
| 11. VM: UE | `./scripts/lab.sh ue start`; `./scripts/lab.sh ue logs` | Processo iniciado, depois registo e PDU confirmados no log |
| 12. VM: IP | `./scripts/lab.sh ue status` | `uesimtun0` e IP dinâmico; não assumir que é sempre o mesmo |

## Operar componentes de forma independente

Executar os comandos da tabela na **VM e na raiz do clone**, exceto os indicados como anfitrião. `lab.sh compose` acrescenta apenas nome do projeto e os dois ficheiros Compose. O comando completo equivalente é:

```bash
docker compose --project-name rfm-tp3 \
  -f deps/free5gc-compose/docker-compose-ulcl.yaml \
  -f config/compose.yaml ps -a
```

| Operação | Comando e verificação |
|---|---|
| Parar todo o cenário | `./scripts/lab.sh stop`; conferir `compose ps -a` |
| Voltar a iniciar | `./scripts/lab.sh up`; conferir 18 `Up`; iniciar UE separadamente |
| Parar / iniciar um serviço | `./scripts/lab.sh compose stop free5gc-smf`; `./scripts/lab.sh compose start free5gc-smf`; consultar o log |
| Reiniciar SMF | `./scripts/lab.sh ue stop`; `./scripts/lab.sh compose restart free5gc-smf`; esperar PFCP; `./scripts/lab.sh ue start` |
| Reiniciar outra NF | `./scripts/lab.sh compose restart free5gc-amf` (substituir serviço); confirmar log e eventuais sessões afetadas |
| UE: iniciar / parar | `./scripts/lab.sh ue start` ou `ue stop`; a gNB e as NFs continuam ativas |
| AMF / SMF | `./scripts/lab.sh compose logs --tail 200 -f free5gc-amf` ou `free5gc-smf` |
| I-UPF / PSA-UPF | `./scripts/lab.sh compose logs --tail 200 -f free5gc-i-upf` ou `free5gc-psa-upf` |
| gNB / UE | `docker logs --tail 200 -f ueransim`; `./scripts/lab.sh ue logs` (o log do processo UE não é o stdout da gNB) |
| Rede Docker | `docker network inspect rfm-tp3_privnet`; `ip -br addr` |
| IP de um contentor | `docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' i-upf` |
| Rotas | `docker exec i-upf ip route`; repetir para `psa-upf` ou `ueransim` |
| PFCP | `docker logs --tail 300 smf 2>&1 \| grep -E 'Association.*Accepted\|Heartbeat Response'` |
| Servidores HTTP | Na VM, `curl --fail http://10.100.200.201:8080/`; repetir `.202` e `.203`. Isto testa os servidores, não o percurso UE |
| Parar Docker | Primeiro `lab.sh stop`; depois `sudo systemctl stop docker docker.socket`; confirmar `systemctl is-active docker` |
| Desligar VM | Depois de parar o cenário, `sudo shutdown -h now`. No anfitrião, `VBoxManage showvminfo "$RFM_VM_NAME"` deve indicar desligada |

Parar mantém contentor e volume; reiniciar termina e volta a executar o processo, podendo invalidar sessões. `compose down` remove contentores/rede do projeto, mas mantém o volume por omissão; logs internos dos contentores removidos podem perder-se. `down -v` apaga a base de dados e **não é o procedimento normal de paragem ou recuperação**. Os logs UE arquivados ficam em `.local/logs`.

### Capturar, recuperar ficheiros e restaurar o baseline

Na VM, a bridge permite uma captura inicial de controlo e túneis. Escolher um ficheiro próprio e terminar com Ctrl+C; o comando ocupa o terminal enquanto captura:

```bash
mkdir -p .local/captures
sudo tcpdump -i br-free5gc -nn -s0 -w .local/captures/controlo.pcap \
  'sctp port 38412 or udp port 8805 or udp port 2152'
```

É esperado o contador de pacotes no fim. Se houver erro de interface/permissão, consultar `ip -br addr` e usar sudo. Para um UPF, obter o PID atual; ele muda após um reinício:

```bash
pid=$(docker inspect -f '{{.State.Pid}}' i-upf)
sudo nsenter -t "$pid" -n tcpdump -i eth0 -nn -s0 -w .local/captures/i-upf.pcap 'udp port 2152 or tcp port 8080'
```

Para copiar o ficheiro, **no anfitrião**, carregar a configuração pessoal e usar o utilizador/caminho da sua instalação:

```bash
source .env.local
scp -i "$RFM_SSH_KEY" -P "$RFM_SSH_PORT" \
  "$RFM_SSH_USER@$RFM_SSH_HOST:rfm-tp3-5g-ulcl-2627/.local/captures/controlo.pcap" .local/
wireshark .local/controlo.pcap
```

Se o clone na VM tiver outro nome/local, adaptar apenas o caminho remoto. Wireshark usa filtros de visualização `ngap`, `nas-5gs`, `pfcp`, `gtp`, `tcp.port == 8080`; estes não são filtros BPF do tcpdump. NAS protegido pode exigir os logs UE/AMF para análise; não se promete decifração automática.

A configuração de trabalho é `.local/config/`. Para restaurar os cinco YAMLs ao baseline, arquivando os anteriores e preservando o assinante/chaves:

```bash
./scripts/lab.sh ue stop
python3 scripts/prepare.py --restore
./scripts/lab.sh compose restart free5gc-smf
./scripts/lab.sh ue start
```

Se tiver alterado também configurações de AMF/UPFs, reiniciar esses serviços ou parar/iniciar o cenário completo. Confirmar a prontidão nos logs e `ue status`. O restauro não elimina a base de dados, não recria chaves e não apaga backups.

## Preparação independente de O1, O2, O3 e O4

As instruções próprias de cada operação, incluindo pré-requisitos, capturas, paragem e restauro, estão em [docs/experiments.md](docs/experiments.md). O1 e O2 podem recolher sinalização durante o mesmo arranque do UE, mas precisam de análises próprias. O3 exige sessão PDU funcional. O4 exige guardar uma referência própria de O3 e coordenar a alteração do SMF com os restantes membros.

## Validação e problemas conhecidos

Consultar [validação e limites de reprodução](docs/validation.md) antes de assumir que outra máquina/versão é equivalente. O [guia de diagnóstico](docs/troubleshooting.md) cobre SSH, módulos, contentores, registo, PFCP, tráfego, captura e recursos. Não usar eliminação de volumes ou reinstalação como primeira resposta a uma falha.

Cada membro pode criar a sua própria VM. Numa única VM partilhada, todos usam o mesmo SMF/UE; combinar reinícios e alterações de configuração. O acesso de outros computadores requer uma configuração de acesso adicional e não foi presumido nem exposto por este projeto.

## Licenças e conteúdo local

Os submódulos mantêm os autores e licenças upstream: [free5gc-compose, Apache-2.0](https://github.com/free5gc/free5gc-compose/blob/v4.1.0/LICENSE.txt) e [gtp5g, GPL-2.0](https://github.com/free5gc/gtp5g/blob/v0.9.14/LICENSE). Os YAMLs adaptados em `config/` derivam do primeiro; a licença está em [config/LICENSE](config/LICENSE). Não se distribuem aqui imagens Docker, discos de VM, chaves pessoais, enunciados, modelos externos, relatórios académicos ou resultados formais. O histórico local anterior foi preservado fora dos ficheiros publicados.
