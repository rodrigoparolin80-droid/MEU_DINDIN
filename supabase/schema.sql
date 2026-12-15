-- =====================================================================
-- meu_dindin — schema do Supabase (Postgres)  ·  VERSÃO 2 (com caixinhas e fixos)
--
-- Rodar INTEIRO no Supabase: SQL Editor > New query > colar > Run.
--
-- Se você já rodou a versão 1 deste arquivo (só categorias/lancamentos/metas),
-- apague aquelas tabelas ANTES (só tem dado de teste). Descomente e rode:
--
--   drop table if exists public.metas, public.lancamentos, public.categorias cascade;
--   drop function if exists public.ao_criar_usuario() cascade;
--   drop function if exists public.semear_categorias(uuid) cascade;
-- =====================================================================

-- ---------------------------------------------------------------------
-- 1. TABELAS
--    Todas têm user_id (default = usuário logado). O RLS (seção 2) garante
--    que cada pessoa só enxerga e altera as próprias linhas.
-- ---------------------------------------------------------------------

-- Categorias. O id é TEXTO de propósito: as padrão usam slug fixo
-- ('salario', 'aporte_caixinha'...) e as criadas pelo usuário usam um id
-- gerado pelo app (CategoriaService.gerarId). Igual ao que era no Firestore.
create table public.categorias (
  user_id   uuid not null default auth.uid() references auth.users (id) on delete cascade,
  id        text not null,
  nome      text not null,
  tipo      text not null check (tipo in ('receita', 'despesa')),
  cor       text not null default '#6B7280',   -- hex, ex.: #F97316
  icone     text not null default '📊',        -- emoji
  ordem     int  not null default 0,
  criado_em timestamptz not null default now(),
  primary key (user_id, id)
);

-- Lançamentos (receitas e despesas).
-- categoria_id e caixinha_id NÃO têm chave estrangeira de propósito: o app
-- sempre permitiu apagar categoria/caixinha mantendo o histórico, e a tela
-- mostra o texto congelado em "descricao" quando o registro some.
create table public.lancamentos (
  id           uuid primary key default gen_random_uuid(),
  user_id      uuid not null default auth.uid() references auth.users (id) on delete cascade,
  categoria_id text not null,
  data         timestamptz not null default now(),
  valor        numeric(14, 2) not null check (valor >= 0),   -- sempre positivo; o sinal vem de "tipo"
  tipo         text not null check (tipo in ('receita', 'despesa')),
  descricao    text not null default '',
  tags         text[] not null default '{}',
  caixinha_id  uuid,                                         -- preenchido em aporte/resgate/encerramento
  fixo_id      uuid,                                         -- preenchido ao lançar a partir de uma conta fixa
  criado_em    timestamptz not null default now()
);

create index lancamentos_user_data_idx      on public.lancamentos (user_id, data desc);
create index lancamentos_user_categoria_idx on public.lancamentos (user_id, categoria_id);
create index lancamentos_user_fixo_idx
  on public.lancamentos (user_id, fixo_id, data desc) where fixo_id is not null;

-- Receitas/despesas fixas (modelos que lembram valor e dia do mês).
create table public.lancamentos_fixos (
  id           uuid primary key default gen_random_uuid(),
  user_id      uuid not null default auth.uid() references auth.users (id) on delete cascade,
  nome         text not null,
  categoria_id text not null,
  valor        numeric(14, 2) not null check (valor >= 0),   -- valor de referência
  tipo         text not null check (tipo in ('receita', 'despesa')),
  dia_do_mes   int  not null default 1 check (dia_do_mes between 1 and 31),
  valor_variavel boolean not null default false,             -- energia/água: estimativa = média dos últimos lançamentos
  criado_em    timestamptz not null default now()
);

create index lancamentos_fixos_user_tipo_dia_idx
  on public.lancamentos_fixos (user_id, tipo, dia_do_mes);

-- Caixinhas (reserva de viagem, emergência, casa própria...).
-- saldo_atual só muda pelas funções aportar/resgatar/encerrar (seção 4).
create table public.caixinhas (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null default auth.uid() references auth.users (id) on delete cascade,
  nome        text not null,
  tipo        text not null default 'custom'
              check (tipo in ('viagem', 'emergencia', 'economia', 'custom')),
  valor_alvo  numeric(14, 2) check (valor_alvo is null or valor_alvo >= 0),
  saldo_atual numeric(14, 2) not null default 0 check (saldo_atual >= 0),
  data_prazo  date,
  icone       text not null default '🎯',
  criado_em   timestamptz not null default now()
);

create index caixinhas_user_criado_idx on public.caixinhas (user_id, criado_em);

-- ---------------------------------------------------------------------
-- 2. SEGURANÇA (Row Level Security): cada usuário só vê e altera o que é dele
--    (visitante/anônimo também é o papel "authenticated")
-- ---------------------------------------------------------------------

alter table public.categorias        enable row level security;
alter table public.lancamentos       enable row level security;
alter table public.lancamentos_fixos enable row level security;
alter table public.caixinhas         enable row level security;

create policy "categorias: somente o dono"
  on public.categorias for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy "lancamentos: somente o dono"
  on public.lancamentos for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy "lancamentos_fixos: somente o dono"
  on public.lancamentos_fixos for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy "caixinhas: somente o dono"
  on public.caixinhas for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

-- ---------------------------------------------------------------------
-- 3. CATEGORIAS PADRÃO para todo usuário novo (inclusive visitante e
--    cadastro por email). Mesma lista de lib/financeiro/models/categoria.dart.
--    Se mudar uma, mude a outra.
-- ---------------------------------------------------------------------

create or replace function public.semear_categorias(p_user uuid)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.categorias (user_id, id, nome, tipo, cor, icone, ordem) values
    (p_user, 'salario',          'Salário',              'receita', '#22C55E', '💰', 1),
    (p_user, 'freelance',        'Freelance',            'receita', '#3B82F6', '💻', 2),
    (p_user, 'bonus',            'Bônus/Prêmio',         'receita', '#F59E0B', '🎁', 3),
    (p_user, 'outro_receita',    'Outro',                'receita', '#8B5CF6', '➕', 99),
    (p_user, 'resgate_caixinha', 'Resgate de caixinha',  'receita', '#0EA5E9', '🐷', 50),
    (p_user, 'alimentacao',      'Alimentação',          'despesa', '#F97316', '🍕', 1),
    (p_user, 'transporte',       'Transporte',           'despesa', '#EF4444', '🚗', 2),
    (p_user, 'habitacao',        'Habitação',            'despesa', '#EC4899', '🏠', 3),
    (p_user, 'saude',            'Saúde',                'despesa', '#06B6D4', '⚕️', 4),
    (p_user, 'educacao',         'Educação',             'despesa', '#3B82F6', '📚', 5),
    (p_user, 'lazer',            'Lazer',                'despesa', '#A855F7', '🎮', 6),
    (p_user, 'servicos',         'Serviços',             'despesa', '#14B8A6', '🔧', 7),
    (p_user, 'compras',          'Compras',              'despesa', '#06B6D4', '🛍️', 8),
    (p_user, 'outro_despesa',    'Outro',                'despesa', '#6B7280', '➖', 99),
    (p_user, 'aporte_caixinha',  'Caixinhas',            'despesa', '#0EA5E9', '🐷', 50)
  on conflict (user_id, id) do nothing;   -- nunca sobrescreve o que o usuário personalizou
$$;

-- Ninguém chama isso pela API; só o trigger abaixo e o SQL Editor.
revoke execute on function public.semear_categorias(uuid) from public, anon, authenticated;

create or replace function public.ao_criar_usuario()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform public.semear_categorias(new.id);
  return new;
end;
$$;

create trigger ao_criar_usuario
  after insert on auth.users
  for each row execute function public.ao_criar_usuario();

-- Opcional/seguro: gera categorias para usuários que já existiam antes deste script
select public.semear_categorias(id) from auth.users;

-- ---------------------------------------------------------------------
-- 4. CAIXINHAS: operações atômicas (substituem o WriteBatch + FieldValue.increment
--    do Firestore). Cada função roda numa transação só: ou faz tudo ou nada.
--    Rodam com as permissões de quem chama, então o RLS continua valendo.
-- ---------------------------------------------------------------------

-- Aporte: soma no saldo da caixinha e registra uma DESPESA do mês.
create or replace function public.aportar_caixinha(
  p_caixinha_id uuid,
  p_valor       numeric,
  p_descricao   text default null
)
returns void
language plpgsql
set search_path = ''
as $$
declare
  v_nome text;
begin
  if p_valor is null or p_valor <= 0 then
    raise exception 'Informe um valor maior que zero';
  end if;

  update public.caixinhas
     set saldo_atual = saldo_atual + p_valor
   where id = p_caixinha_id
  returning nome into v_nome;

  if not found then
    raise exception 'Caixinha não encontrada';
  end if;

  insert into public.categorias (id, nome, tipo, cor, icone, ordem)
  values ('aporte_caixinha', 'Caixinhas', 'despesa', '#0EA5E9', '🐷', 50)
  on conflict (user_id, id) do nothing;

  insert into public.lancamentos (categoria_id, valor, tipo, descricao, caixinha_id)
  values ('aporte_caixinha', p_valor, 'despesa',
          coalesce(nullif(btrim(p_descricao), ''), 'Aporte: ' || v_nome),
          p_caixinha_id);
end;
$$;

-- Resgate: tira do saldo e registra uma RECEITA. Recusa se o saldo não cobre
-- (checagem feita no banco, vale mesmo com dois aparelhos ao mesmo tempo).
create or replace function public.resgatar_caixinha(
  p_caixinha_id uuid,
  p_valor       numeric,
  p_descricao   text default null
)
returns void
language plpgsql
set search_path = ''
as $$
declare
  v_nome  text;
  v_saldo numeric;
begin
  if p_valor is null or p_valor <= 0 then
    raise exception 'Informe um valor maior que zero';
  end if;

  select nome, saldo_atual into v_nome, v_saldo
    from public.caixinhas
   where id = p_caixinha_id
     for update;

  if not found then
    raise exception 'Caixinha não encontrada';
  end if;

  if p_valor > v_saldo then
    raise exception 'Saldo insuficiente na caixinha';
  end if;

  update public.caixinhas
     set saldo_atual = saldo_atual - p_valor
   where id = p_caixinha_id;

  insert into public.categorias (id, nome, tipo, cor, icone, ordem)
  values ('resgate_caixinha', 'Resgate de caixinha', 'receita', '#0EA5E9', '🐷', 50)
  on conflict (user_id, id) do nothing;

  insert into public.lancamentos (categoria_id, valor, tipo, descricao, caixinha_id)
  values ('resgate_caixinha', p_valor, 'receita',
          coalesce(nullif(btrim(p_descricao), ''), 'Resgate: ' || v_nome),
          p_caixinha_id);
end;
$$;

-- Encerrar: se ainda há saldo, ele volta como RECEITA "Encerramento: <nome>"
-- e a caixinha é apagada, tudo junto. O histórico de aportes/resgates fica.
create or replace function public.encerrar_caixinha(p_caixinha_id uuid)
returns void
language plpgsql
set search_path = ''
as $$
declare
  v_nome  text;
  v_saldo numeric;
begin
  select nome, saldo_atual into v_nome, v_saldo
    from public.caixinhas
   where id = p_caixinha_id
     for update;

  if not found then
    raise exception 'Caixinha não encontrada';
  end if;

  if v_saldo > 0 then
    insert into public.categorias (id, nome, tipo, cor, icone, ordem)
    values ('resgate_caixinha', 'Resgate de caixinha', 'receita', '#0EA5E9', '🐷', 50)
    on conflict (user_id, id) do nothing;

    insert into public.lancamentos (categoria_id, valor, tipo, descricao, caixinha_id)
    values ('resgate_caixinha', v_saldo, 'receita', 'Encerramento: ' || v_nome, p_caixinha_id);
  end if;

  delete from public.caixinhas where id = p_caixinha_id;
end;
$$;

-- Só usuário logado (inclusive visitante) pode chamar.
revoke execute on function public.aportar_caixinha(uuid, numeric, text)   from public, anon;
revoke execute on function public.resgatar_caixinha(uuid, numeric, text)  from public, anon;
revoke execute on function public.encerrar_caixinha(uuid)                 from public, anon;
grant  execute on function public.aportar_caixinha(uuid, numeric, text)   to authenticated;
grant  execute on function public.resgatar_caixinha(uuid, numeric, text)  to authenticated;
grant  execute on function public.encerrar_caixinha(uuid)                 to authenticated;

-- ---------------------------------------------------------------------
-- 5. REALTIME: as telas atualizam na hora (os streams do app dependem disso).
--    Vem DESLIGADO em tabela nova; sem isto cada tela só carrega uma vez.
-- ---------------------------------------------------------------------

alter publication supabase_realtime
  add table public.lancamentos, public.categorias, public.caixinhas, public.lancamentos_fixos;
