# Notícias e Newsletters (`extensoes-e-engines/noticias-e-newsletters`)

> Caso de uso aninhado em `extensoes-e-engines/`.

## Visão Geral
Gerencia o portal jornalístico (`vendor/engines/journal`): redação multilíngue de notícias com workflow `draft`/`review`/`published`, agendamento de publicação/expiração de capa, compartilhamento entre sites da rede, 6 componentes de exibição e envio/assinatura de newsletters. 🟢

## Responsabilidades
- Controlar ciclo editorial (`STATUS_LIST = %w(draft review published)`), agendamento futuro (`scheduled?`), lixeira e clonagem (`new_or_clone`). 🟢
- Gerenciar destaque de capa (`front`) e ordenação (`NewsPositionObserver`) por portal via `journal_news_sites`. 🟢
- Permitir assinatura de newsletters com confirmação por token e registro de disparos (`journal_newsletter_histories`). 🟢

## Regras de Negócio
- `date_begin_at` recebe `Time.current` automaticamente se deixado em branco (`news.rb:227-229`). 🟢
- Scope `:published` exige `status == 'published'` AND `(date_begin_at IS NULL OR date_begin_at <= Time.current)` (`news.rb:29`). 🟢
- Notícias compartilhadas recebem `front`, `position` e `categories` independentes no site destino via `Journal::NewsSite`. 🟢
- Mover ou restaurar da lixeira aciona `reindex_news_site` no Searchkick (`news.rb:67-72`). 🟢

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|-----------|-------------------|
| RF-01 | Publicar, agendar, destacar na capa e enviar notícias para a lixeira | Must | Notícia agendada só aparece após `date_begin_at`; capa expira após `date_end_at` |
| RF-02 | Compartilhar e descompartilhar notícias entre sites mantendo ordenação independente | Must | Compartilhar cria `journal_news_sites` no site alvo sem duplicar `journal_news` |
| RF-03 | Gerenciar assinantes de newsletter (opt-in por token) e histórico de envios | Should | Assinante só recebe após `confirm = true`; envio grava `Journal::NewsletterHistories` |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Disponibilidade | Fallback SQL completo quando `ELASTICSEARCH_URL` ausente | `vendor/engines/journal/app/models/journal/news.rb:173-219` | 🟢 |

## Critérios de Aceitação

```gherkin
Dado uma notícia criada com status="published" e date_begin_at para amanhã
Quando o endpoint público lista notícias publicadas
Então ela não é exibida até date_begin_at <= Time.current

Dado uma notícia compartilhada do site A para o site B
Quando o editor do site B altera position/front na sua capa
Então a ordenação no site A permanece inalterada
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| Notícias, agendamento, capa e compartilhamento | Must | Core editorial dos portais institucionais |
| Newsletters | Should | Funcionalidade complementar |

## Rastreabilidade de Código

| Arquivo | Função / Classe | Cobertura |
|---------|-----------------|-----------|
| `vendor/engines/journal/app/models/journal/news.rb` | `Journal::News` | 🟢 |
| `vendor/engines/journal/app/models/journal/{news_site,newsletter,newsletter_histories,news_position_observer}.rb` | Models e observer | 🟢 |
| `vendor/engines/journal/app/controllers/journal/` | Controllers público e admin | 🟢 |
