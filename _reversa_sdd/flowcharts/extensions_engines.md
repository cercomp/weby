# Fluxograma — Módulo `extensions_engines`

> Gerado pelo **Arqueólogo** (Reversa v1.3.6) | Confiança: 🟢 CONFIRMADO

## Registro, Isolamento de Rotas e Compartilhamento Multi-Site das Engines

```mermaid
flowchart TD
    Boot["Boot Rails: config/initializers/weby.rb"] --> LoadEng["Carrega vendor/engines/*/init.rb + lib/weby/extensions/*.rb"]
    LoadEng --> Reg["Registra em Weby.extensions (calendar, feedback, journal, sticker, gallery; acadufg comentado)"]
    Reg --> Rights["Weby::Rights mescla rights.yml do core com rights.yml de cada engine"]

    Req["Request em subdomínio de um site"] --> Constraint{"Weby::Extension#matches?(request): site.has_extension(name)?"}
    Constraint -->|Não instalada no site| NextRoute["Ignora rotas da engine (404)"]
    Constraint -->|Instalada| EngCtrl["Despacha para Controller da Engine"]

    EngCtrl --> Share{"Ação de compartilhamento (News / Event / Banner)?"}
    Share -->|Sim| JoinTbl["Cria vínculo em journal_news_sites / calendar_event_sites / sticker_banner_sites"]
    Share -->|Não| CRUD["Executa fluxo da engine (ex: News draft/review/published, Feedback + Captcha, Calendar JSON)"]
    JoinTbl --> Audit["record_activity registra diffs inclusive da tabela de junção"]
    CRUD --> Audit
```
