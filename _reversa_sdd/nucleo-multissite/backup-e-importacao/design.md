# Backup e Importação de Portais, Design Técnico

## Interface

| Método | Caminho | Entrada | Saída | Status codes |
|--------|---------|---------|-------|--------------|
| GET | `/admin/backups` | — | Tela HTML de opções | 200, 403 |
| GET | `/admin/generate` | `type` (`JSON`/`XML`), flags booleanas | Binário `application/zip` | 200, 403 |
| POST | `/admin/import` | `upload` (`.xml`/`.json`) | Redirect com flash | 302, 403 |

## Fluxo Principal
1. `generate` monta hash `h[:include]` conforme checkboxes recebidos, serializa via `s.to_json(h)` ou `s.to_xml(h)` em `tmp/<site_id>/`. 🟢
2. Se `params[:repositories] && params[:files]`, `read_files_for_zip` lista objetos S3 (`ENV['STORAGE_BUCKET']`) ou arquivos em `public/up/<site_id>` e grava no ZIP. 🟢
3. Envia o ZIP completo em memória (`send_data(File.read(...))`). 🟢
4. `import` faz parse via `Nori` (XML) ou `JSON.parse`, reseta `Import::Application::CONVAR` e chama `.import` em cascata nos models. 🟢

## Fluxos Alternativos
- **Skin já existente com o mesmo tema:** `Skin.import` atualiza atributos e executa `destroy_all` nos `components` e `styles` existentes antes de reimportar (`app/models/skin.rb:34-40`). 🟢
- **Extensão já instalada:** `Extension.import` ignora duplicata (⚠️ `backups_controller` chama `Extension.unscoped.find_by_name` sem filtrar `site_id`, o que impede importar extensão se qualquer outro site já a tiver — bug legado em `app/models/extension.rb:26`). 🟢

## Dependências
- `zip-zip` (`rubyzip`), `nori`, `activemodel-serializers-xml`, `aws-sdk-s3`. 🟢

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| Tabela de conversão de IDs em constante global `Import::Application::CONVAR` | `app/controllers/application_controller.rb:540-547` | 🟢 |
| Execução síncrona em memória no controller | `app/controllers/sites/admin/backups_controller.rb:70-71` | 🟢 |

## Estado Interno
- Diretório temporário `tmp/<site_id>/` (sobrescrito a cada execução). 🟢
- `Import::Application::CONVAR` compartilhado globalmente no processo Ruby. 🟢

## Observabilidade
- Sem logging dedicado ou tratamento estruturado de falhas parciais na importação (flash de erro está comentado na linha 105). 🟢

## Riscos e Lacunas
- 🔴 `Component.import` executa `eval(attrs['settings'])` sobre o payload importado — vetor grave de RCE se o arquivo importado for manipulado (DT-01).
- 🟡 `Import::Application::CONVAR` não é thread-safe sob Puma multi-thread (DT-05).
- 🟡 Exportação síncrona de sites grandes com muitos arquivos pode estourar timeout HTTP/memória (candidato a padrão assíncrono similar ao `AlbumZipService`).
