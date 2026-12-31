# Relatório de Evoluções: `develop` vs `master` (Weby CMS)

> Documento vivo mantido no repositório até o merge de `develop` na branch `master`.
> Consolida as **13 evoluções** (`#1` a `#13`), **estatísticas de desenvolvimento** e **estimativa de custo (cenário médio)**.

## 1. Evoluções, Ganhos e Benefícios (`#1` a `#13`)

| # | Evolução | Indicador / Ganho | Benefício prático para quem usa e opera a plataforma |
| :---: | :--- | :--- | :--- |
| **#1** | **Central de Ajuda Integrada (`/help`)** | **1** central nativa (`/ajuda`) · **100%** das rotinas principais | Guias práticos e ajuda contextual sem sair do painel (`Alt+H`), reduzindo dúvidas repetitivas no suporte. |
| **#2** | **Limpeza e Modernização do Sistema** | **1** engine legada removida (`acadufg`) + **886** arquivos obsoletos excluídos | Base mais simples de manter, mais leve para instalar e menos propensa a falhas em atualizações. |
| **#3** | **Calendário de Eventos e Encurtador Nativo** | Até **93 dias / 500 eventos** · **4** tipos de conteúdo (`/p`, `/n`, `/e`, `/a`) | Filtro por intervalo, leitura mobile, botão **Google Calendar**, links curtos (`/r/:code`) e compartilhamento respeitando posição (`none`/topo/meio/rodapé) e redes da aba **Social**. |
| **#4** | **Segurança e Estabilidade em Produção** | **0** privilégios `root` · **3** classes críticas bloqueadas | Execução com menor privilégio (`weby`/`worker`) e proteção contra RCE e SSRF/XSS/DoS em `/fp`. |
| **#5** | **Histórico de Atividades Mais Claro** | **100%** do foco no trecho alterado | Auditoria mais rápida, sem necessidade de comparar manualmente textos inteiros antes e depois. |
| **#6** | **Diagnóstico Rápido de Erros (*Fix-First*)** | **100%** erros HTTP 500 com código único · retenção **>90 dias** | Desenvolvimento ativo (*fix-first*): a equipe descobre e corrige falhas antes mesmo da notificação ou abertura de chamado pelo usuário. |
| **#7** | **Pipeline CI/CD e Imagens Base OS** | **`-57,9%`** cache quente (`21m34s` → `9m04s`) · **`-44,9%`** base OS (`11m52s`) | Correções e novidades chegam muito mais rápido em homologação e produção, evitando builds desnecessários em docs. |
| **#8** | **Paginação Ultra-Leve (Kaminari → Pagy)** | **25× a +40×** mais rápido · **~97%** menos objetos (`~184` vs `~6.400+`)* · máx. **100**/pág | Menos uso de RAM, menos pausas de coleta de lixo e maior capacidade para picos de acesso simultâneos. |
| **#9** | **Novo Sistema de Uploads (Fases 0 a 4)** | **`-35% a -55%`** peso WebP · **`-60% a -80%`** RAM (100 fotos) · **`0%`** tráfego web · até **20 MB** | Envio direto ao storage com barra real, conversão WebP, multipart, ClamAV opcional e compatibilidade com arquivos antigos. |
| **#10** | **Governança de Mídia (`/admin/media_governance`)** | **1** painel central · lixeira **>30 dias** · **3** atalhos/site | Visão de espaço por portal, simulação segura (*dry-run*) para limpeza e acesso rápido ao repositório e álbuns. |
| **#11** | **Novo Painel Global (`/admin`) e UX** | **6** KPIs · **4** serviços ao vivo · ranking **top 5** sites | Saúde de PostgreSQL, Redis, libvips e ClamAV em tempo real, menu recolhível (`Alt+B`), filtros padronizados, drag-and-drop na galeria, botões compactos em `admin/skins/`, seletor `#mini_layout` corrigido no drawer e alinhamento do campo de *slug* (`.input-group-addon`). |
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

## 3. Estimativa de Custo de Implementação (Cenário Médio)

> **Premissa de cálculo:** taxa média ponderada de mercado brasileiro para equipe **Pleno/Sênior** (incluindo desenvolvimento, testes e gestão técnica leve) = **R$ 160,00 / hora**. Jornada de referência: **160 h / mês-pessoa**.

### Custo Estimado por Evolução (`#1` a `#13`)

| # | Evolução | Esforço (h) | Valor (R$ 160/h) |
| :---: | :--- | :---: | :---: |
| **#1** | Central de Ajuda Integrada (`/help`) | 28 h | R$ 4.480 |
| **#2** | Limpeza e Modernização do Sistema | 24 h | R$ 3.840 |
| **#3** | Calendário de Eventos e Encurtador Nativo | 44 h | R$ 7.040 |
| **#4** | Segurança e Estabilidade em Produção | 32 h | R$ 5.120 |
| **#5** | Histórico de Atividades Mais Claro | 12 h | R$ 1.920 |
| **#6** | Diagnóstico Rápido de Erros (*Fix-First*) | 26 h | R$ 4.160 |
| **#7** | Pipeline CI/CD e Imagens Base OS v2 | 30 h | R$ 4.800 |
| **#8** | Paginação Ultra-Leve (Kaminari → Pagy 9.4.0) | 28 h | R$ 4.480 |
| **#9** | Novo Sistema de Uploads (Fases 0 a 4) | 88 h | R$ 14.080 |
| **#10** | Governança de Mídia (`/admin/media_governance`) | 22 h | R$ 3.520 |
| **#11** | Novo Painel Global (`/admin`) e UX/Temas | 52 h | R$ 8.320 |
| **#12** | Identidade Visual Weby × UFG e Manual da Marca | 32 h | R$ 5.120 |
| **#13** | APIs por Site e Permissões Granulares | 50 h | R$ 8.000 |
| — | **Subtotal — Engenharia & Desenvolvimento** | **468 h** | **R$ 74.880** |
| — | **QA, Documentação, PDFs & Coordenação (+15%)** | **70 h** | **R$ 11.200** |
| — | **TOTAL ESTIMADO (Cenário Médio)** | **538 h** | **R$ 86.080** |

- **Esforço total equivalente:** **~3,4 meses-pessoa** (`538 h ÷ 160 h/mês`).
- **Comparativo de sensibilidade (mesmo escopo de 538 h):**
  - **Enxuto / equipe interna (`R$ 110/h`):** **R$ 59.180**
  - **Médio / referência (`R$ 160/h`):** **R$ 86.080**
  - **Consultoria enterprise (`R$ 230/h`):** **R$ 123.740**

> *Nota:* a estimativa representa o custo de **contratação externa equivalente** para reproduzir todo o pacote entregue na branch `develop`, destacando a **economia institucional** gerada pela evolução interna no Cercomp/UFG.

---

## 4. Checklist para Merge (`develop` → `master`)

- [ ] Executar as 4 migrations pendentes em homologação/produção (`short_urls`, `error_logs`, `shrine_data` e permissões em `apps`).
- [ ] Configurar CORS no bucket S3/Ceph para habilitar uploads diretos pelo navegador.
- [ ] Validar as imagens base do sistema (v2) no pipeline GitLab CI.
- [ ] Executar migração gradual de leitura dos arquivos antigos conforme [guia-rollout-uploads.md](guia-rollout-uploads.md).
- [ ] Revisar permissões dos Apps de API existentes após a migration e restringir ao menor privilégio necessário.
- [ ] Validar os endpoints públicos e autenticados de `pages`, `news`, `events`, `banners`, `menus` e `menu_items`.
- [ ] Atualizar este relatório e regenerar o PDF caso novas entregas entrem em `develop` antes do merge.

---

## 5. Histórico de Revisões

| Revisão | Commit `develop` | Commit `master` | Observações |
| :--- | :--- | :--- | :--- |
| Rev. 5 | `e1ad040fe` | `36ea45da5` | Inserida a Seção 3 com estimativa de custo (cenário médio: 538 h / R$ 86.080) e faixa de sensibilidade; Checklist e Histórico avançados para Seções 4 e 5. |
| Rev. 6 | `local (pós-e1ad040fe)` | `36ea45da5` | Ajustes de UX e conformidade: ícones compactos de novo componente/filho em `admin/skins/`, correção do seletor de Local (`#mini_layout`) no drawer lateral, correção do campo `slug` (`.input-group-addon` em `.input-group` flex) e compartilhamento nativo respeitando posição (`none`) e redes configuradas na aba Social. |
