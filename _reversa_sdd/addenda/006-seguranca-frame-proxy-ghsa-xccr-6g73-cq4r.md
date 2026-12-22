# Adendo 006 — Blindagem de `GET /fp` (`Sites::PagesController#frame`) — GHSA-xccr-6g73-cq4r

- **Data:** 2026-12-22
- **Referência:** `GHSA-xccr-6g73-cq4r` (SSRF + XSS + DoS em `Sites::PagesController#frame`)
- **Decisão:** Opção B — manter `GET /fp` por compatibilidade com possíveis `<iframe src="/fp?url=...">` em páginas legadas, substituindo `URI.open` e `html_safe` bruto pelo helper blindado `Weby::SafeFrameFetcher`.

## O que mudou

1. **`lib/weby/safe_frame_fetcher.rb` (novo):**
   - Aceita apenas esquemas `http` e `https` (parse estrito via `URI.parse`, rejeitando caracteres de controle/multilinha e `userinfo`).
   - Allowlist opcional por variável de ambiente `FRAME_PROXY_ALLOWED_HOSTS` (lista separada por vírgulas; aceita host exato ou subdomínio).
   - Resolução DNS com bloqueio de endereços não públicos (`BLOCKED_CIDRS`: loopback, RFC 1918, CGNAT, link-local / cloud metadata `169.254.0.0/16`, multicast, reservadas, IPv6 não global e IPv4-mapped IPv6 `::ffff:...`).
   - *DNS pinning* (`http.ipaddr = pinned_ip`) para mitigar *DNS rebinding*.
   - Revalidação manual de redirects (`MAX_REDIRECTS = 3`).
   - Timeouts (`OPEN_TIMEOUT = 3s`, `READ_TIMEOUT = 5s`), allowlist de `Content-Type` (`text/html`, `text/plain`, `application/xhtml+xml`) e leitura em streaming com teto de `2 MB` (`MAX_BODY_BYTES`).
   - Sanitização de HTML via `Loofah.fragment(html).scrub!(:prune)` (com fallback `ERB::Util.html_escape`).
2. **`app/controllers/sites/pages_controller.rb`:**
   - Removeu `URI.open` e o regex `/^(http|ftp)/`.
   - Passou a usar `Weby::SafeFrameFetcher.fetch` e `Weby::SafeFrameFetcher.sanitize_html`.
   - Define `Content-Security-Policy` restritivo (`sandbox; default-src 'none'; style-src 'unsafe-inline'; img-src https: http: data:; base-uri 'none'; form-action 'none'`) e `X-Content-Type-Options: nosniff`, com `layout: false`.
   - Retorna status HTTP semânticos (`422` para URL inválida/bloqueada/redirect excessivo/tipo não suportado, `504` para timeout e `502` para erro de rede/tamanho).
3. **Testes:**
   - `spec/lib/weby/safe_frame_fetcher_spec.rb` (novo, isolado com `--network none`): 14 exemplos, 0 falhas.
   - `spec/controllers/sites/pages_controller_spec.rb`: atualizado para esperar `422` em URL inválida e testar bloqueio de loopback SSRF.

## Nota operacional

- Para restringir ainda mais o proxy em produção/homologação, recomenda-se configurar `FRAME_PROXY_ALLOWED_HOSTS` (ex.: `ufg.br`).
- Como o endpoint é mantido por compatibilidade, recomenda-se monitorar os logs HTTP de produção por acessos a `GET /fp` e remover a rota no futuro caso não haja uso real.
