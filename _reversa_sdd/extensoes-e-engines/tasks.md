# Extensões e Rails Engines, Tarefas de Implementação

## Pré-requisitos
- [ ] `nucleo-multissite`, `autenticacao-e-rbac` e `cms-paginas-e-menus` disponíveis

## Tarefas
- [ ] T-01, Aplicar whitelist de ordenação SQL em `Journal::News.get_news_db` e `Calendar::Event.get_events_db`
  - Origem no legado: `vendor/engines/journal/app/models/journal/news.rb:203-219`, `vendor/engines/calendar/app/models/calendar/event.rb:225-243`
  - Critério de pronto: Ordenação SQL protegida contra injeção de colunas arbitrárias
  - Confiança: 🟢

- [ ] T-02, Substituir `YAML.load` por `YAML.safe_load` em `Calendar::Event#sync_fields`, remover método duplicado `same_date?` e trocar `eval` por `safe_constantize` em `Weby::Extension#initialize`
  - Origem no legado: `vendor/engines/calendar/app/models/calendar/event.rb:72-103`, `lib/weby/extension.rb:7`
  - Critério de pronto: Zero `YAML.load`/`eval` inseguros e sem métodos duplicados
  - Confiança: 🟢

- [ ] T-03, Decidir destino da engine `acadufg` após resposta de Q-01 (reativar ou arquivar/remover)
  - Origem no legado: `vendor/engines/acadufg/init.rb`
  - Critério de pronto: Status oficial refletido no código e documentação
  - Confiança: 🔴

## Tarefas de Teste
- [ ] TT-01, Testar isolamento de rotas por `Weby::Extension#matches?`, agendamento de notícias, compartilhamento de eventos/banners e envio de feedback com captcha

## Ordem Sugerida
1. T-01 → T-02 → TT-01 → T-03 (após Q-01)

## Lacunas Pendentes (🔴)
- Q-01: Confirmar se `acadufg` está oficialmente descontinuada
