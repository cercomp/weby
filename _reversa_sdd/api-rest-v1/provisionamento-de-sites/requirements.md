# Provisionamento de Sites via API (`api-rest-v1/provisionamento-de-sites`)

> Caso de uso aninhado em `api-rest-v1/`.

## Visão Geral
Permite que sistemas institucionais externos criem, atualizem gestores/configurações e removam portais Weby automaticamente em operação transacional única. 🟢

## Responsabilidades
- Validar existência dos `managers` e do `theme` antes de persistir o site. 🟢
- Criar `Site`, atribuir papel `Administrador` (`permissions: 'Admin'`) aos gestores, instanciar a `Skin` ativa, popular componentes padrão do tema (`theme.populate`) e semear os 4 papéis padrão (`Weby::Rights.seed_roles`). 🟢
- Permitir troca integral dos administradores locais via `PATCH/PUT` e remoção via `DELETE`. 🟢

## Regras de Negócio
- Falha em qualquer etapa (managers vazios, gestor inexistente, tema inexistente ou validação do `Site`) aciona `ActiveRecord::Rollback` sem deixar site parcial (`sites_controller.rb:65-88`). 🟢
- `theme.populate` usa `managers.first` como autor dos elementos iniciais criados pelo tema (`sites_controller.rb:84`). 🟢
- `Weby::Rights.seed_roles(site.id)` roda logo após `create_site(site)` retornar verdadeiro (`sites_controller.rb:21-22`). 🟢

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|-----------|-------------------|
| RF-01 | Criar site completo em transação com managers, tema populado e papéis padrão | Must | Portal nasce pronto para acesso e administração imediata |
| RF-02 | Atualizar gestores locais substituindo o papel `local_admin` anterior | Should | Somente os `managers` enviados permanecem como Admin Local |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Integridade | Atomicidade via `ActiveRecord::Base.transaction` | `app/controllers/api/v1/sites_controller.rb:66` | 🟢 |

## Critérios de Aceitação

```gherkin
Dado um App autenticado enviando POST /api/v1/sites com tema inexistente "nao_existe"
Quando create_site executa
Então a transação faz rollback, nenhum Site é criado e retorna HTTP 403 com "Tema não encontrado"

Dado um site existente com gestor A
Quando o App envia PATCH /api/v1/sites/:id com managers=[B]
Então o papel local_admin anterior é recriado contendo apenas o gestor B
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| Criação transacional de site completo | Must | Principal caso de uso da API v1 |

## Rastreabilidade de Código

| Arquivo | Função / Classe | Cobertura |
|---------|-----------------|-----------|
| `app/controllers/api/v1/sites_controller.rb` | `create`, `create_site`, `update`, `destroy` | 🟢 |
