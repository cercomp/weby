# Eventos, Banners e Fale Conosco, Tarefas de Implementação

## Pré-requisitos
- [ ] Tabelas `calendar_*`, `sticker_*`, `feedback_*`

## Tarefas
- [ ] T-01, Trocar `YAML.load` por `YAML.safe_load`, remover `same_date?` duplicado e aplicar whitelist em `get_events_db`
  - Origem no legado: `vendor/engines/calendar/app/models/calendar/event.rb:72-103,225-243`
  - Critério de pronto: Sem `YAML.load`, sem método duplicado e ordenação segura
  - Confiança: 🟢

## Tarefas de Teste
- [ ] TT-01, Testar `Calendar::Event#share_with`, `as_fullcalendar_json`, vigência de `Sticker::Banner` e envio `Feedback::Message` com captcha

## Ordem Sugerida
1. T-01 → TT-01

## Lacunas Pendentes (🔴)
Nenhuma lacuna aberta.
