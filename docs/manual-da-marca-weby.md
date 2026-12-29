# Manual da Marca — Weby CMS (UFG)

> **Versão:** 1.0 · **Data:** Dezembro de 2026 · **Órgão responsável:** Cercomp / Universidade Federal de Goiás (UFG)  
> **Referência institucional:** [Manual de Uso da Marca UFG](https://ufg.br/p/51425-marca-ufg) (SECOM / UFG)

---

## 1. Conceito e Inspiração

A nova identidade visual do **Weby CMS** traduz visualmente o papel da plataforma dentro do ecossistema digital da **Universidade Federal de Goiás (UFG)**:

- **O círculo central vazado** representa o **CMS Weby** — o núcleo aberto, contínuo e integrador que orquestra conteúdo, identidade, segurança e publicação em um único ambiente.
- **Os seis hexágonos de tamanhos variados e alternados** representam os **múltiplos portais e sites da UFG** (pró-reitorias, unidades acadêmicas, programas, laboratórios, eventos e projetos). A forma hexagonal é uma homenagem direta à **colmeia oficial da marca UFG**, reinterpretada para o contexto digital.
- **As seis hastes conectoras** simbolizam a **integração, o fluxo de dados e a interoperabilidade** entre o núcleo central e cada site hospedado na plataforma.
- **O contraste cromático** entre o azul institucional **`#0067AC`** e o azul-marinho **`#0B2D4D`** reforça modernidade, confiança tecnológica e rigor acadêmico.

> *Em síntese: um núcleo comum que une a diversidade de portais da UFG em uma rede coesa, aberta e escalável.*

---

## 2. Versões Oficiais e Catálogo de Assets

Todos os logotipos oficiais são distribuídos em **SVG vetorial puro** (sem elemento `<text>`), garantindo fidelidade absoluta em qualquer navegador, sistema operacional, resolução ou impressão — mesmo sem fontes instaladas localmente.

| Versão | Arquivo | Dimensões / ViewBox | Uso recomendado |
| :--- | :--- | :--- | :--- |
| **Horizontal (clara)** | `app/assets/images/weby-logo-horizontal.svg` | `398 × 148` | Cabeçalhos em fundo branco ou claro (`application`, `weby_pages`, `weby_sessions`, `_webybar`) |
| **Horizontal (escura)** | `app/assets/images/weby-logo-horizontal-dark.svg` | `398 × 148` | Cabeçalhos e painéis em modo escuro (`/admin`) |
| **Ícone (claro)** | `app/assets/images/weby-logo.svg` | `160 × 160` | Avatar padrão de sites, card lateral do menu, atalho de login, páginas `404`/`500` |
| **Ícone (escuro)** | `app/assets/images/weby-logo-dark.svg` | `160 × 160` | Uso isolado do símbolo sobre fundos escuros |
| **Favicon SVG** | `app/assets/images/favicon.svg` | `160 × 160` (fundo transparente) | Navegadores modernos (`image/svg+xml`) |
| **Favicon ICO** | `app/assets/images/favicon.ico` | `16 / 32 / 48 px` | Compatibilidade com navegadores legados e favoritos |
| **PNG horizontal (60px)** | `app/assets/images/weby-logo-60.png` | altura `60 px` | E-mails, relatórios e integrações sem suporte a SVG |
| **PNG filler (128px)** | `app/assets/images/weby-filler.png` | `128 × 128 px` | Compatibilidade legada de miniatura padrão |
| **PNG navbar (36px)** | `app/assets/images/weby-navbar.png` | altura `36 px` | Compatibilidade legada de barra superior |
| **PNG shortcut (32px)** | `app/assets/images/weby-shortcut.png` | `32 × 32 px` | Compatibilidade legada de atalho de login |

---

## 3. Paleta de Cores Oficial

### Modo Claro (Institucional / Padrão)

| Cor | HEX | RGB | CMYK (aprox.) | Token CSS (`/admin`) | Aplicação |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Azul Institucional UFG** | `#0067AC` | `0, 103, 172` | `100, 40, 0, 0` | `--weby-primary` | Hexágonos maiores, letra **y**, botões e links primários |
| **Azul-Marinho Weby** | `#0B2D4D` | `11, 45, 77` | `86, 42, 0, 70` | `--weby-primary-deep` | Círculo central, hastes, hexágonos menores e barra lateral |
| **Azul Vivo (apoio)** | `#0284C7` | `2, 132, 199` | `99, 34, 0, 22` | `--weby-teal` | Realces e transições de interface |
| **Preto Institucional** | `#000000` | `0, 0, 0` | `0, 0, 0, 100` | — | Letras **web** na assinatura horizontal clara |
| **Branco** | `#FFFFFF` | `255, 255, 255` | `0, 0, 0, 0` | `--weby-surface-elevated` | Fundos neutros e contraste do favicon |

### Modo Escuro (`/admin` e Fundos Noturnos)

| Cor | HEX | RGB | Token CSS (`/admin`) | Aplicação |
| :--- | :--- | :--- | :--- | :--- |
| **Azul Celeste** | `#38BDF8` | `56, 189, 248` | `--weby-primary` | Hexágonos maiores, letra **y**, links e destaques |
| **Azul Claro (foco)** | `#7DD3FC` | `125, 211, 252` | `--weby-primary-deep` | Hover, foco e ícones ativos |
| **Cinza Gelo** | `#E2E8F0` | `226, 232, 240` | `--weby-ink` | Hexágonos menores sobre fundo escuro |
| **Cinza Névoa** | `#CBD5E1` | `203, 213, 225` | — | Círculo central e hastes conectoras |
| **Branco Suave** | `#F8FAFC` | `248, 250, 252` | — | Letras **web** na assinatura horizontal escura |

### Integração com o Painel `/admin`

O tema padrão **Weby** em `app/assets/stylesheets/admin_appearance.scss` reflete integralmente esta paleta (com alternância automática entre a logo clara e a logo escura):

- **Barra lateral (gradiente):** `#071E33 → #0B2D4D` com destaque ativo em `#38BDF8` / `#7DD3FC`.
- **Faixa do header (gradiente):** `#0B2D4D → #0067AC → #38BDF8`.
- Além do tema **Weby**, o usuário pode escolher **Paletas** (8 opções pré-cadastradas), **Minimal** ou **Personalizado** no botão **Aparência**.

---

## 4. Tipografia

- **Família institucional de referência:** *Myriad Roman* (conforme o Manual de Uso da Marca UFG), combinada com estética geométrica limpa de cantos arredondados.
- **Wordmark oficial:** desenhado em curvas vetoriais puras (`stroke-width: 10.5`, terminações arredondadas `round`), preservando leitura amigável e contemporânea.
- **Pilha recomendada para interfaces digitais:**  
  `"Segoe UI", -apple-system, BlinkMacSystemFont, "Roboto", "Helvetica Neue", Arial, sans-serif`

---

## 5. Área de Proteção e Tamanhos Mínimos

- **Área de respiro (zona de segurança):** mantenha ao redor da marca uma margem livre equivalente ao **diâmetro do círculo central** (`1x`). Nenhum texto, borda ou elemento gráfico deve invadir esse espaço.
- **Tamanho mínimo digital (horizontal):** `120 px` de largura.
- **Tamanho mínimo digital (ícone isolado):** `24 × 24 px` (`16 × 16 px` exclusivamente via `favicon.ico` / `favicon.svg`).
- **Tamanho mínimo impresso (horizontal):** `28 mm` de largura.

---

## 6. Usos Incorretos (O que evitar)

1. **Não distorcer** a proporção da marca (esticar horizontal ou verticalmente).
2. **Não aplicar a versão clara sobre fundos escuros** nem a versão escura sobre fundos claros.
3. **Não alterar arbitrariamente as cores oficiais** (`#0067AC` e `#0B2D4D`) em peças institucionais.
4. **Não remover o círculo central, as hastes ou os hexágonos** — cada elemento carrega parte do significado da marca.
5. **Não adicionar sombras, brilhos, contornos ou efeitos 3D** ao símbolo ou ao wordmark.
6. **Não rotacionar ou inclinar** a composição fora do eixo horizontal padrão.

---

## 7. Referências e Governança

- **Manual de Uso da Marca UFG (SECOM / UFG):** <https://ufg.br/p/51425-marca-ufg>
- **Versão em PDF deste manual:** [docs/manual-da-marca-weby.pdf](manual-da-marca-weby.pdf)
- **Código-fonte e assets oficiais:** `app/assets/images/weby-logo*.svg` e `app/assets/stylesheets/admin_appearance.scss`
- **Histórico:** `v1.0` (`2026-12`) — Lançamento da identidade Weby × UFG (círculo central integrador + 6 hexágonos alternados em azul institucional `#0067AC` e azul-marinho `#0B2D4D`).
