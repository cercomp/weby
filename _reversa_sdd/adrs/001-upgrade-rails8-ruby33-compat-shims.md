# ADR-001: Upgrade para Rails 8.1.4.1 e Ruby 3.3.14 com Shims de Compatibilidade

- **Status:** Aceito (Retroativo) — 🟢 CONFIRMADO
- **Data estimada:** 2026-11-21 (`77834f125`, `094697c3f`, `5d1204889`, `4937c4d40`, `d50344e19`)
- **Contexto:** O Weby rodava sobre pilha Rails legada com dependências descontinuadas (`rails-assets.org` offline, Paperclip legado, SimpleCaptcha2, Sprockets 3.7.2). Manter Ruby/Rails antigos expunha a plataforma institucional a vulnerabilidades de segurança e incompatibilidade com sistemas operacionais modernos.
- **Decisão:** Atualizar o runtime para **Ruby 3.3.14** e **Rails 8.1.4.1** preservando `config.load_defaults 5.0`, vendorizando gems de assets (`vendor/gems/rails-assets-*`), usando fork mantido do Paperclip (`leo-souza/paperclip`) e isolando diferenças de API em initializers de compatibilidade (`active_model_errors_legacy_options.rb`, `active_record_strict_loading_compat.rb`, `sprockets_deprecation_compat.rb`, `uri_legacy_escape.rb`, patch `CHECKS` em `paperclip.rb`).
- **Impacto:** Permite operar com suporte de segurança moderno e bootsnap/Puma 8 sem reescrita big-bang dos 5 engines e 16 componentes, ao custo de manter shims pontuais até eventual migração de Paperclip → ActiveStorage e Sprockets → pipeline moderno.
