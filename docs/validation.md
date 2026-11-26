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

**Pendente de execução antes da publicação.** Esta secção será atualizada apenas com os resultados efetivamente observados, distinguindo os testes estáticos, a execução em VM independente e as limitações. A sintaxe Compose e as revisões fixadas já foram verificadas durante a preparação.
