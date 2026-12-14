# Extensões e Rails Engines (`extensoes-e-engines`)

> Módulo de topo correspondente a `extensions_engines` (`granularity: hybrid`).

## Visão Geral
Implementa a arquitetura plugável de extensões opt-in por portal (`Extension`, `Weby::Extension`) e os 5 Rails Engines em `vendor/engines/`: **`journal`** (notícias e newsletters), **`calendar`** (eventos), **`sticker`** (banners), **`feedback`** (fale conosco) e **`acadufg`** (integração acadêmica atualmente comentada). 🟢

## Responsabilidades
- Registrar extensões externas (`vendor/engines/*/init.rb`) e extensões do core (`lib/weby/extensions/*.rb`) no boot e montar suas rotas sob constraint por site. 🟢
- Isolar rotas e componentes de cada extensão para responder apenas em portais que possuam o registro correspondente em `extensions`. 🟢
- Fornecer publicação, agendamento, lixeira, busca dual (ES/DB) e compartilhamento cross-site em notícias, eventos e banners. 🟢
- Fornecer formulários de contato com grupos de destinatários e proteção SimpleCaptcha (`feedback`). 🟢

## Regras de Negócio
- `Extension` é única por `(site_id, name)` e expõe suas chaves `settings` (JSONB) via metaprogramação no `after_find` (`app/models/extension.rb:5-18`). 🟢
- `Weby::Extension#matches?(request)` libera rotas da engine somente quando `site.has_extension(@name)` é verdadeiro (`lib/weby/extension.rb:14-23`). 🟢
- Notícias (`Journal::News`) possuem 3 status (`draft`, `review`, `published`) e agendamento por `date_begin_at`/`date_end_at` (`vendor/engines/journal/app/models/journal/news.rb:9,29-35`). 🟢
- Eventos (`Calendar::Event`) suportam compartilhamento via `event_sites` (`share_with`) e hierarquia `parent_event_id` com `ON DELETE CASCADE` (`vendor/engines/calendar/app/models/calendar/event.rb:245-257`). 🟢
- Banners (`Sticker::Banner`) respeitam janela `date_begin_at..date_end_at`, flag `publish`, compartilhamento (`shareable`) e contagem de cliques (`click_count`). 🟢
- Engine `acadufg` está com registro comentado em `vendor/engines/acadufg/init.rb` — status oficial pendente em `questions.md` (Q-01). 🔴

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|-----------|-------------------|
| RF-01 | Isolar rotas e componentes de cada engine conforme extensões instaladas no site | Must | Site sem `journal` instalado recebe 404 nas rotas `/news` |
| RF-02 | Prover gestão de notícias com fluxo `draft`/`review`/`published`, agendamento, capa, compartilhamento e newsletters (`journal`) | Must | Notícia futura não aparece em `:published`; compartilhamento cria `journal_news_sites` |
| RF-03 | Prover gestão de eventos, feed FullCalendar e compartilhamento (`calendar`) | Must | `/calendar` retorna JSON FullCalendar; `share_with` bloqueia duplicata/auto-compartilhamento |
| RF-04 | Prover gestão de banners com vigência, ordenação, compartilhamento e API JSON `/banners` (`sticker`) | Must | Banners fora de vigência ou `publish=false` são ocultados |
| RF-05 | Prover Fale Conosco com grupos de e-mails e SimpleCaptcha (`feedback`) | Must | Envio público valida captcha, grava `Feedback::Message` e envia e-mail aos grupos |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Segurança | Proteção SimpleCaptcha no envio público de `feedback` | `app/controllers/application_controller.rb:4`, `vendor/engines/feedback/` | 🟢 |
| Disponibilidade | Busca dual Elasticsearch/PostgreSQL em `Journal::News` e `Calendar::Event` | `news.rb:173-180`, `event.rb:174-181` | 🟢 |

## Critérios de Aceitação

```gherkin
Dado um site A sem a extensão "calendar" instalada
Quando um visitante acessa /events no site A
Então Weby::Extension#matches? retorna false e o servidor responde 404

Dado uma notícia com status "published" e date_begin_at no futuro (amanhã)
Quando o portal lista Journal::News.published
Então a notícia agendada não é retornada até o relógio atingir date_begin_at
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| Engine `journal` (notícias e newsletters) | Must | Principal conteúdo dinâmico dos portais |
| Engines `calendar`, `sticker`, `feedback` | Must | Extensões institucionais ativas na maioria dos sites |
| Engine `acadufg` | Won't | Registro comentado em `init.rb`, pendente Q-01 |

## Casos de Uso Aninhados
- [noticias-e-newsletters/](./noticias-e-newsletters/requirements.md) — Engine `journal` (fluxo editorial, capa, compartilhamento, newsletters)
- [eventos-banners-e-feedback/](./eventos-banners-e-feedback/requirements.md) — Engines `calendar`, `sticker` e `feedback`

## Rastreabilidade de Código

| Arquivo | Função / Classe | Cobertura |
|---------|-----------------|-----------|
| `app/models/extension.rb`, `lib/weby/extension.rb` | Arquitetura de extensões | 🟢 |
| `vendor/engines/journal/` | Engine `journal` | 🟢 |
| `vendor/engines/calendar/` | Engine `calendar` | 🟢 |
| `vendor/engines/sticker/` | Engine `sticker` | 🟢 |
| `vendor/engines/feedback/` | Engine `feedback` | 🟢 |
| `vendor/engines/acadufg/` | Engine `acadufg` (comentada) | 🔴 |
