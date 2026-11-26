# Validação do baseline e limites

## Instalação original — 26/11/2026

Foi validada uma VM Ubuntu Server 22.04.5 amd64 com kernel 5.15.0-204-generic, 4 CPUs e 4 GiB RAM, Docker 29.1.3, Compose 2.40.3, NFs free5GC v4.1.0, UERANSIM 3.3.0 e gtp5g v0.9.14.

| Verificação técnica | Estado observado |
|---|---|
| 18 contentores, sem OOM ou reinícios automáticos na janela observada | PASS |
| gNB ligada ao AMF, UE registado, sessão PDU e interface TUN | PASS |
| PFCP com ambos os UPFs e respostas de heartbeat | PASS |
| Um HTTP por destino D1/D2/D3 pela interface UE | PASS |
| Permissões de captura/leitura em bridge e namespaces | PASS |
| Paragem dos serviços, desligamento da VM e novo arranque | PASS após repetir um comando de arranque imediato |
| Imagens, configurações e dados estáticos do assinante preservados | PASS |
| Relatório académico e evidências anteriores preservados | PASS |
| Ausência absoluta de linhas ERRO | FAIL: ocorrências iniciais recuperadas em WebUI/CHF |
| APIs especializadas, billing integral, endurance prolongada e acesso de outros computadores | NOT VERIFIED |

As ocorrências recuperadas e as instruções de diagnóstico estão no [guia de problemas](troubleshooting.md). Não se apresentam como falhas corrigidas sem evidência. O ciclo completo de billing não é um pré-requisito analítico que se tenha certificado para o TP.

A validação fez apenas smoke tests. Nenhuma comparação formal O1/O3, tabela analítica, diagrama, resposta ou resultado de alteração O4 integra este repositório. Os logs históricos, capturas, relatório académico e ficheiros pessoais continuam locais e foram excluídos da publicação.

## Preparação do repositório

- Dependências Git fixadas por commit, sem duplicar o código upstream na história do projeto.
- Todas as 18 referências de imagens efetivas fixadas por digest no override.
- Configurações não secretas mantêm a topologia, DNN/slice, destinos e regra de referência.
- `prepare.py` gera chaves próprias por instalação e estado ignorado pelo Git; não necessita de ficheiros pessoais anteriores.
- Os certificados de demonstração upstream ficam numa cópia local partilhada pelos serviços, permitindo atualização do certificado NRF sem sujar o submódulo.
- O arranque normal usa as imagens locais; pull apenas explícito e por digest.
- Não se publicam os scripts que automatizavam A/B ou produziam resumos analíticos de GTP-U.

## Teste de clone limpo desta revisão

Executado em 26/11/2026 numa segunda VM, criada de raiz a partir da ISO Ubuntu Server 22.04.5 amd64 cujo SHA-256 consta do manifesto. Recursos: 4 CPUs, 4 GiB de RAM e disco virtual de 30 GiB. A instalação original permaneceu desligada durante este teste.

Antes da publicação, o código foi transportado por Git bundle e clonado com a branch `main` explícita. Os submódulos foram obtidos dos repositórios públicos, os pacotes dos arquivos Ubuntu e as imagens dos registos públicos pelos digests fixados. Não foram copiados discos, estado MongoDB, configurações pessoais ou chaves da instalação original. Foram criados um utilizador, uma chave SSH e segredos de assinante independentes. O sudo sem palavra-passe usado nesta VM descartável permitiu a execução não interativa; o procedimento normal admite sudo com palavra-passe.

| Verificação na VM independente | Resultado |
|---|---|
| Clone recursivo, revisões Git e referências imutáveis das 18 imagens | PASS |
| Instalação dos pacotes nas versões documentadas e compilação de gtp5g 0.9.14 | PASS |
| Kernel 5.15.0-204-generic, TUN, encaminhamento e Docker | PASS |
| Preparação idempotente, segredos próprios e perfil de assinante coerente | PASS |
| 18 contentores em execução; sem OOM ou reinícios automáticos na janela observada | PASS |
| Registo do UE, sessão PDU e interface `uesimtun0` | PASS |
| Ambos os UPFs operacionais e respostas PFCP de heartbeat | PASS |
| Um pedido HTTP a cada D1/D2/D3 pela interface UE, com resposta esperada | PASS |
| WebUI HTTP 200 através do encaminhamento NAT e helper SSH público | PASS |
| Compilação do filtro e captura/leitura temporária de um pacote PFCP | PASS |
| Paragem, restauro do baseline e reinício completo do sistema operativo | PASS |
| Após reiniciar: mesmas imagens e chaves, 18 serviços e três pedidos HTTP bem-sucedidos | PASS |
| Árvore Git limpa após preparação, compilação e execução | PASS |

O restauro foi testado acrescentando apenas um comentário à cópia local de `uerouting.yaml` e verificando a igualdade com o baseline depois de `prepare.py --restore`. Não foi alterado o prefixo de destino nem realizado o ensaio O4. A captura temporária foi eliminada depois da leitura; não constitui uma análise académica.

O teste revelou que `sudo -v` isolado falhava num smoke test não interativo mesmo com sudo autorizado sem palavra-passe. O helper passou a tentar `sudo -n true` antes de pedir autenticação; o smoke test completo passou antes e depois do reinício. Os comandos de instalação com versões explícitas do README foram novamente executados na VM independente e aceitaram todos os pacotes instalados.

## Limites da verificação

A instalação do sistema anfitrião e do VirtualBox não foi repetida de raiz; foi usado o anfitrião existente com a versão documentada. Outros anfitriões, arquiteturas ARM, kernels e versões de dependências não foram validados. O teste cobre arranque, conectividade e diagnóstico básicos, não disponibilidade prolongada, billing integral, descodificação NAS ou as análises formais O1–O4. Os pacotes transitivos dependem dos arquivos Ubuntu; fixar versões não garante que esses arquivos continuem disponíveis no futuro. Os certificados upstream e as credenciais iniciais da WebUI são exclusivamente de demonstração.
