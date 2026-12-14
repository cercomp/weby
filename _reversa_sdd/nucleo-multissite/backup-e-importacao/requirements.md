# Backup e Importação de Portais (`nucleo-multissite/backup-e-importacao`)

> Caso de uso aninhado em `nucleo-multissite/`.

## Visão Geral
Permite a administradores globais e locais exportar seletivamente dados e arquivos de um site em pacote ZIP (contendo metadados JSON ou XML + mídias do repositório) e reimportar metadados para outro portal reescrevendo referências de IDs e caminhos `/up/<site_id>`. 🟢

## Responsabilidades
- Serializar seletivamente `pages`, `own_news`, `events`, `repositories`, `own_banners`, `menus`, `skins`, `extensions`, `locales` e `messages` em JSON ou XML. 🟢
- Empacotar arquivos físicos do site lendo de S3 (`up/<site_id>/`) ou disco local (`public/up/<site_id>`). 🟢
- Importar XML (`Nori`) ou JSON recriando entidades em ordem de dependência e traduzindo IDs antigos → novos. 🟢

## Regras de Negócio
- Acesso restrito a usuários autenticados com permissão (`check_authorization` — apenas Superadmin e Admin Local, pois `backups` não existe em `rights.yml`). 🟢
- A importação segue ordem fixa obrigatória: `repositories` → `own_banners` → `pages` → `own_news` → `events` → `menus` → `skins` → `extensions` → `messages` (`backups_controller.rb:89-100`). 🟢
- URLs internas `/up/<old_site_id>` em textos de páginas, notícias, eventos e componentes são reescritas para `/up/<new_site_id>` (`page.rb:68`, `component.rb:31-32`, `news.rb:94`, `event.rb:120`). 🟢
- Se o `user_id` original não existir no banco destino, o registro assume o `current_user.id` que executou a importação (`page.rb:65`, `repository.rb:182`). 🟢

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|-----------|-------------------|
| RF-01 | Gerar ZIP com JSON ou XML das entidades selecionadas e arquivos opcionais | Should | Resposta `application/zip` contendo arquivo de dados e pasta `repository/` quando `files` marcado |
| RF-02 | Importar arquivo XML/JSON recriando registros e remapeando referências de `repository_id` e `menu_id` | Should | Entidades recriadas no site alvo apontam para os novos IDs sem corromper referências |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Segurança | Exige `require_user` e `check_authorization` | `app/controllers/sites/admin/backups_controller.rb:2-3` | 🟢 |

## Critérios de Aceitação

```gherkin
Dado um admin local no portal "graduacao" com páginas e arquivos no S3
Quando solicita GET /admin/generate?type=JSON&pages=1&repositories=1&files=1
Então recebe um ZIP contendo graduacao.json e os arquivos sob repository/

Dado um arquivo XML/JSON exportado de outro portal
Quando um admin local envia o arquivo em POST /admin/import
Então os registros são importados na ordem de dependência com URLs /up/<id> ajustadas para o site atual
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| Exportação JSON/XML + ZIP | Should | Ferramenta administrativa eventual |
| Importação com remapeamento de IDs | Should | Útil em migrações entre portais |

## Rastreabilidade de Código

| Arquivo | Função / Classe | Cobertura |
|---------|-----------------|-----------|
| `app/controllers/sites/admin/backups_controller.rb` | `Sites::Admin::BackupsController` | 🟢 |
| `app/models/skin.rb`, `page.rb`, `repository.rb`, `component.rb`, `menu_item.rb` | `.import` | 🟢 |
