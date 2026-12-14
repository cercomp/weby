# Eventos, Banners e Fale Conosco (`extensoes-e-engines/eventos-banners-e-feedback`)

> Caso de uso aninhado em `extensoes-e-engines/`.

## Visão Geral
Cobre as três extensões institucionais complementares ativas: agenda de eventos (`calendar`, com FullCalendar e compartilhamento), banners promocionais (`sticker`, com vigência, cliques e API JSON) e formulário Fale Conosco (`feedback`, com grupos de destinatários e SimpleCaptcha). 🟢

## Responsabilidades
- **`calendar`:** manter eventos multilíngues (`name`, `place`, `information`), tipos (`regional`/`national`/`international`), feed FullCalendar JSON, lixeira e compartilhamento (`share_with`). 🟢
- **`sticker`:** manter banners com imagem/texto, vigência (`date_begin_at..date_end_at`), destino polimórfico ou URL, ordenação (`BannerSitePositionObserver`), compartilhamento (`shareable`), contagem de cliques e listagem JSON `/banners`. 🟢
- **`feedback`:** manter grupos de e-mails (`Feedback::Group`), receber mensagens públicas com validação captcha, enviar e-mails e controlar `read_status`. 🟢

## Regras de Negócio
- `Calendar::Event` exige `begin_at` e `name`/`place` no `i18ns`; `share_with` recusa auto-compartilhamento ou compartilhamento duplicado (`event.rb:13,30,245-257`). 🟢
- `Sticker::Banner` exige `title` e `user_id`, inicializa `date_begin_at = Time.current` se vazio e respeita scopes `available` e `published` (`banner.rb:12-16,83-85`). 🟢
- `Feedback::Message` vincula-se a 1 ou mais `Feedback::Group` via `feedback_messages_groups` e inicia com `read_status = false`. 🟢

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|-----------|-------------------|
| RF-01 | Criar, compartilhar e exibir eventos em lista e FullCalendar JSON (`calendar`) | Must | `/calendar` retorna JSON no formato FullCalendar; filtro por intervalo `start..end` funciona |
| RF-02 | Criar, ordenar, compartilhar e expor banners vigentes (`sticker`) | Must | Banners expirados ou `publish=false` não aparecem em `/banners` nem no componente `banner_list` |
| RF-03 | Receber mensagens no Fale Conosco com grupos de destinatários e captcha (`feedback`) | Must | Captcha inválido rejeita envio; válido persiste `Feedback::Message` e notifica grupo |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Segurança | Anti-spam via `SimpleCaptcha` no formulário público de `feedback` | `vendor/engines/feedback/app/controllers/feedback/messages_controller.rb` | 🟢 |

## Critérios de Aceitação

```gherkin
Dado um evento do site A já compartilhado com o site B
Quando share_with(site_B) é chamado novamente
Então retorna false sem criar duplicata em calendar_event_sites

Dado um banner com publish=true e date_end_at no passado
Quando a lista pública de banners vigentes é consultada
Então o banner expirado não é retornado
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| `calendar`, `sticker`, `feedback` | Must | Extensões institucionais ativas nos portais |

## Rastreabilidade de Código

| Arquivo | Função / Classe | Cobertura |
|---------|-----------------|-----------|
| `vendor/engines/calendar/app/models/calendar/event.rb` | `Calendar::Event` | 🟢 |
| `vendor/engines/sticker/app/models/sticker/banner.rb` | `Sticker::Banner` | 🟢 |
| `vendor/engines/feedback/` | `Feedback::Group`, `Feedback::Message` | 🟢 |
