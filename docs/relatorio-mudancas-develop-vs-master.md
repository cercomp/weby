# Relatório de Evoluções: `develop` vs `master` (Weby CMS)

> Documento vivo mantido no repositório até o merge de `develop` na branch `master`.
> Consolida as **13 evoluções** (`#1` a `#13`) em uma única tabela executiva e apresenta as **estatísticas de desenvolvimento** da branch.

## 1. Evoluções, Ganhos e Benefícios (`#1` a `#13`)

| # | Evolução | Indicador / Ganho | Benefício prático para quem usa e opera a plataforma |
| :---: | :--- | :--- | :--- |
| **#1** | **Central de Ajuda Integrada (`/help`)** | **1** central nativa (`/ajuda`) · **100%** das rotinas principais | Guias práticos e ajuda contextual sem sair do painel (`Alt+H`), reduzindo dúvidas repetitivas no suporte. |
| **#2** | **Limpeza e Modernização do Sistema** | **1** engine legada removida (`acadufg`) + **886** arquivos obsoletos excluídos | Base mais simples de manter, mais leve para instalar e menos propensa a falhas em atualizações. |
| **#3** | **Calendário de Eventos e Encurtador Nativo** | Até **93 dias / 500 eventos** · **4** tipos de conteúdo (`/p`, `/n`, `/e`, `/a`) | Filtro por intervalo, leitura mobile, botão **Google Calendar** e links curtos próprios (`/r/:code`) sem depender de serviços externos. |
| **#4** | **Segurança e Estabilidade em Produção** | **0** privilégios `root` · **3** classes críticas bloqueadas | Execução com menor privilégio (`weby`/`worker`) e proteção contra RCE e SSRF/XSS/DoS em `/fp`. |
| **#5** | **Histórico de Atividades Mais Claro** | **100%** do foco no trecho alterado | Auditoria mais rápida, sem necessidade de comparar manualmente textos inteiros antes e depois. |
| **#6** | **Diagnóstico Rápido de Erros (*Fix-First*)** | **100%** erros HTTP 500 com código único · retenção **>90 dias** | Desenvolvimento ativo (*fix-first*): a equipe descobre e corrige falhas antes mesmo da notificação ou abertura de chamado pelo usuário. |
| **#7** | **Pipeline CI/CD e Imagens Base OS** | **`-57,9%`** cache quente (`21m34s` → `9m04s`) · **`-44,9%`** base OS (`11m52s`) | Correções e novidades chegam muito mais rápido em homologação e produção, evitando builds desnecessários em docs. |
| **#8** | **Paginação Ultra-Leve (Kaminari → Pagy)** | **25× a +40×** mais rápido · **~97%** menos objetos (`~184` vs `~6.400+`)* · máx. **100**/pág | Menos uso de RAM, menos pausas de coleta de lixo e maior capacidade para picos de acesso simultâneos. |
| **#9** | **Novo Sistema de Uploads (Fases 0 a 4)** | **`-35% a -55%`** peso WebP · **`-60% a -80%`** RAM (100 fotos) · **`0%`** tráfego web · até **20 MB** | Envio direto ao storage com barra real, conversão WebP, multipart, ClamAV opcional e compatibilidade com arquivos antigos. |
| **#10** | **Governança de Mídia (`/admin/media_governance`)** | **1** painel central · lixeira **>30 dias** · **3** atalhos/site | Visão de espaço por portal, simulação segura (*dry-run*) para limpeza e acesso rápido ao repositório e álbuns. |
| **#11** | **Novo Painel Global (`/admin`) e UX** | **6** KPIs · **4** serviços ao vivo · ranking **top 5** sites | Saúde de PostgreSQL, Redis, libvips e ClamAV em tempo real, menu recolhível (`Alt+B`), filtros padronizados e drag-and-drop na galeria. |
| **#12** | **Identidade Visual Weby × UFG** | **8** paletas + tema Weby + Personalizado · **3** modos (Claro/Escuro/Auto) | Visual inspirado na logo da UFG que fortalece o **sentimento de pertencimento** da comunidade por ser criado, mantido e evoluído pela equipe de TI institucional. |
| **#13** | **APIs por Site e Permissões Granulares** | **6** recursos/site · **21** permissões (**11** globais + **10** locais) · **100%** escrita protegida | Apps interoperáveis fora do painel (ex.: app sob medida para jornalista em campo publicar áudio, vídeo e texto em tempo real) com autonomia local e menor privilégio. |

> *\*Nota de transparência (benchmark oficial `ddnexus/pagy`):* o ganho de **25× a +40×** ocorre na lógica de cálculo e montagem da barra de paginação. As consultas SQL ao banco continuam com tempo similar; o benefício real em produção é a **queda drástica de memória por requisição e maior estabilidade sob tráfego intenso**.

---

## 2. Estatísticas de Desenvolvimento da Branch (`develop` vs `master`)

| Métrica | Valor | Detalhe |
| :--- | :---: | :--- |
| **Commits totais** | **94** | **70** entregas diretas + **24** merges |
| **Funcionalidades (macro-entregas)** | **13** | Numeradas de `#1` a `#13` na Tabela 1 |
| **Linhas adicionadas** | **`+24.629`** | Novas funcionalidades, testes, UI e documentação |
| **Linhas removidas** | **`-2.715`** | Limpeza de código legado e refatorações |
| **Saldo líquido de linhas** | **`+21.914`** | Evolução líquida da base de código |
| **Arquivos alterados** | **1.127** | **143** adicionados · **98** modificados · **886** removidos (`830` em `lib/weby`, `35` em `vendor/engines/acadufg`) |
| **Novas migrations** | **4** | `short_urls`, `error_logs`, `shrine_data`, permissões de `apps` |
| **Novos testes automatizados** | **12** | Novos arquivos em `spec/` (+ **15** arquivos `spec/` alterados no total) |
| **Documentação atualizada** | **17** | Guias Markdown, manuais e relatórios PDF em `docs/` |

### Distribuição das Entregas Diretas por Tipo (70 commits sem merges)

| Tipo | Qtd. | Participação |
| :--- | :---: | :---: |
| `feat` (funcionalidades) | **25** | 35,7% |
| `fix` (correções) | **15** | 21,4% |
| `docs` (documentação) | **11** | 15,7% |
| `chore` (manutenção/limpeza) | **8** | 11,4% |
| `style` (interface/visual) | **7** | 10,0% |
| `perf` (desempenho/CI-CD) | **3** | 4,3% |
| Outros | **1** | 1,4% |

---

## 3. Checklist para Merge (`develop` → `master`)

- [ ] Executar as 4 migrations pendentes em homologação/produção (`short_urls`, `error_logs`, `shrine_data` e permissões em `apps`).
- [ ] Configurar CORS no bucket S3/Ceph para habilitar uploads diretos pelo navegador.
- [ ] Validar as imagens base do sistema (v2) no pipeline GitLab CI.
- [ ] Executar migração gradual de leitura dos arquivos antigos conforme [guia-rollout-uploads.md](guia-rollout-uploads.md).
- [ ] Revisar permissões dos Apps de API existentes após a migration e restringir ao menor privilégio necessário.
- [ ] Validar os endpoints públicos e autenticados de `pages`, `news`, `events`, `banners`, `menus` e `menu_items`.
- [ ] Atualizar este relatório e regenerar o PDF caso novas entregas entrem em `develop` antes do merge.

---

## 4. Histórico de Revisões

| Revisão | Commit `develop` | Commit `master` | Observações |
| :--- | :--- | :--- | :--- |
| Rev. 4 | `8435ba03f` | `36ea45da5` | Consolidadas as 13 evoluções na Tabela 1 (com sentimento de pertencimento da identidade Weby × UFG) e adicionada a Seção 2 visual com estatísticas de commits, linhas, arquivos e entregas. |
