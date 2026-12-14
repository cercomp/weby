# Download ZIP Assíncrono, Tarefas de Implementação

## Pré-requisitos
- [ ] Sidekiq escutando fila `zip_downloads` + Redis + credenciais S3

## Tarefas
- [ ] T-01, Configurar/validar regra de lifecycle S3 (ou limpeza assíncrona) para objetos `up/*/albums/*/cache/album_*.zip` obsoletos
  - Origem no legado: `lib/weby/album_zip_service.rb:38-40,223-233`
  - Critério de pronto: Storage de cache não cresce indefinidamente após edições de álbuns
  - Confiança: 🔴

## Tarefas de Teste
- [ ] TT-01, Testar deduplicação de lock Redis, retry em erro, Presigned URL e bloqueio anti-bot

## Ordem Sugerida
1. TT-01 → T-01 (após Q-04)

## Lacunas Pendentes (🔴)
- Q-04: Confirmar lifecycle policy no Ceph/S3
