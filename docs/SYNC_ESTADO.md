# app_sync_estado: resumo do celular para a gerência

Os apps Android e iPhone gravam, a cada rodada de envio e no máximo 1x por minuto, uma linha por usuário e aparelho
(`servidor.gravar('app_sync_estado', [...])`, upsert por `id`). É "melhor esforço": se a tabela não existir
ou der qualquer erro, o app ignora, não registra erro, não pausa o envio e só tenta de novo 30 min depois.
Sem trabalho nenhum, manda só um "sinal de vida" a cada 5 min. A gravação acontece com o app aberto
(em segundo plano não manda). A criação da tabela no servidor é feita pela sessão do backend.

## Formato da linha

| coluna | tipo | conteúdo |
|---|---|---|
| `id` | text, chave | `<user_id>:<aparelho_id>` (estável por usuário + aparelho) |
| `user_id` | uuid | `auth.uid()` do vistoriador |
| `email` | text | e-mail do login (`Sessao.email`) |
| `aparelho_id` | text | uuid gerado na primeira abertura (arquivo `medida_envio.json`) |
| `versao_app` | text | `apk-<número>` (ou `dev`) |
| `fotos_pendentes` | int | fotos/vídeos/miniaturas ainda não confirmados |
| `dados_pendentes` | int | retratos de vistoria ainda não confirmados |
| `ultima_sync_em` | timestamptz | última rodada com fotos enviadas e sem falha |
| `kbps_medio` | numeric | velocidade média (kbit/s, média móvel das rodadas) |
| `kbps_ultima` | numeric | velocidade da última rodada com envio |
| `rede` | text | `wifi`, `movel` ou `desconhecida` |
| `fotos_enviadas_total` | int | fotos enviadas desde a instalação |
| `bytes_enviados_total` | bigint | bytes enviados desde a instalação |
| `falhas_total` | int | falhas de envio desde a instalação |
| `erro_recente` | text | texto da falha mais recente |
| `erro_em` | timestamptz | quando ocorreu |
| `plataforma` | text | `android` ou `iphone` (padrão `android`) |
| `atualizado_em` | timestamptz | quando o app gravou esta linha |

## SQL de migração sugerido

```sql
create table if not exists public.app_sync_estado (
  id text primary key,
  user_id uuid not null default auth.uid(),
  email text not null default '',
  aparelho_id text not null,
  versao_app text not null default '',
  fotos_pendentes integer not null default 0,
  dados_pendentes integer not null default 0,
  ultima_sync_em timestamptz,
  kbps_medio numeric not null default 0,
  kbps_ultima numeric not null default 0,
  rede text not null default 'desconhecida' check (rede in ('wifi', 'movel', 'desconhecida')),
  fotos_enviadas_total integer not null default 0,
  bytes_enviados_total bigint not null default 0,
  falhas_total integer not null default 0,
  erro_recente text,
  erro_em timestamptz,
  plataforma text not null default 'android' check (plataforma in ('android', 'iphone')),
  atualizado_em timestamptz not null default now()
);

create index if not exists app_sync_estado_atualizado on public.app_sync_estado (atualizado_em desc);

alter table public.app_sync_estado enable row level security;

-- O vistoriador só grava a própria linha (insert e update, pois o app faz upsert).
create policy app_sync_estado_insert on public.app_sync_estado
  for insert to authenticated
  with check (user_id = auth.uid() and id like auth.uid()::text || ':%');

create policy app_sync_estado_update on public.app_sync_estado
  for update to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid() and id like auth.uid()::text || ':%');

-- O escritório lê tudo. Ajuste a função ao jeito que o projeto já identifica o escritório
-- (ex.: a mesma checagem usada nas políticas de app_vistorias).
create policy app_sync_estado_escritorio_le on public.app_sync_estado
  for select to authenticated
  using (public.eh_escritorio());   -- TROCAR pela função/regra real do projeto

-- O vistoriador também pode ler a própria linha (opcional).
create policy app_sync_estado_le_propria on public.app_sync_estado
  for select to authenticated
  using (user_id = auth.uid());
```

Observações:
- `eh_escritorio()` é um nome de exemplo; usar a regra que o backend já tem para o painel.
- O app manda `on_conflict=id` com `resolution=merge-duplicates`: por isso a política de `update` é necessária.
- O painel pode mostrar "sem sinal há X min" comparando `atualizado_em` com a hora atual.
- Os números de velocidade medem a rodada inteira (bytes enviados / tempo da rodada), então incluem o tempo de
  calcular SHA-256/MD5 e de gravar no banco; valem para comparar aparelhos e redes, não como teste de velocidade.
