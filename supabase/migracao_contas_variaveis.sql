-- =====================================================================
-- Migração: contas de valor variável (energia, água...)
--
-- Rodar UMA vez no Supabase: SQL Editor > New query > colar > Run.
-- Pode rodar de novo sem problema (usa "if not exists").
-- Instalações novas já têm isto no schema.sql.
-- =====================================================================

-- Marca a conta fixa como de valor variável: a estimativa passa a ser a
-- média dos últimos 3 lançamentos dela.
alter table public.lancamentos_fixos
  add column if not exists valor_variavel boolean not null default false;

-- Liga o lançamento ao cadastro fixo que o originou ("Lançar este mês").
-- Sem chave estrangeira de propósito (como categoria_id e caixinha_id):
-- apagar o cadastro fixo não apaga o histórico. Lançamentos antigos ficam null.
alter table public.lancamentos
  add column if not exists fixo_id uuid;

create index if not exists lancamentos_user_fixo_idx
  on public.lancamentos (user_id, fixo_id, data desc)
  where fixo_id is not null;
