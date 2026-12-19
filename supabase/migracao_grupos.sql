-- =====================================================================
-- Migração: GRUPOS / FAMÍLIAS (Fase 2)
--
-- Rodar UMA vez no Supabase: SQL Editor > New query > colar > Run.
-- Pode rodar de novo sem problema (idempotente).
-- Instalações novas já têm tudo isto no schema.sql.
--
-- O que muda:
--   * O dono dos dados deixa de ser a pessoa (user_id) e passa a ser o GRUPO
--     (grupo_id). Quem é membro do grupo enxerga e edita os dados dele.
--   * Todo usuário que já existe ganha um grupo pessoal ("Meu controle") com
--     TODOS os dados que ele já tinha. Nada se perde.
--   * Uma pessoa pode estar em vários grupos (o app mostra um por vez).
--   * Convite por código de 8 caracteres (válido por 7 dias, só o
--     administrador vê/gera).
--
-- ATENÇÃO: depois de rodar, use a versão nova do app. A versão antiga não
-- sabe de grupos e não consegue mais gravar.
-- =====================================================================

-- ---------------------------------------------------------------------
-- 1. TABELAS NOVAS
-- ---------------------------------------------------------------------

-- Gera um código de convite de 8 caracteres (sem 0/O/1/I, que confundem).
-- Usa só bytes "puros" do uuid aleatório (os bytes 6 e 8 têm bits fixos).
create or replace function public.gerar_codigo_convite()
returns text
language plpgsql
volatile
set search_path = ''
as $$
declare
  alfabeto constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';   -- 32 símbolos
  posicoes constant int[] := array[0, 1, 2, 3, 4, 5, 9, 10];
  h text;
  r text;
  p int;
begin
  loop
    h := replace(gen_random_uuid()::text, '-', '');
    r := '';
    foreach p in array posicoes loop
      r := r || substr(alfabeto,
                       1 + (get_byte(decode(substr(h, p * 2 + 1, 2), 'hex'), 0) % 32),
                       1);
    end loop;
    exit when not exists (select 1 from public.grupos where codigo_convite = r);
  end loop;
  return r;
end;
$$;

create table if not exists public.grupos (
  id               uuid primary key default gen_random_uuid(),
  nome             text not null check (char_length(btrim(nome)) between 1 and 60),
  pessoal          boolean not null default false,   -- grupo criado automaticamente para a pessoa
  codigo_convite   text unique,                      -- null = sem convite aberto
  codigo_expira_em timestamptz,
  criado_por       uuid references auth.users (id) on delete set null,
  criado_em        timestamptz not null default now()
);

create table if not exists public.grupo_membros (
  grupo_id  uuid not null references public.grupos (id) on delete cascade,
  user_id   uuid not null references auth.users (id) on delete cascade,
  papel     text not null default 'membro' check (papel in ('administrador', 'membro')),
  entrou_em timestamptz not null default now(),
  primary key (grupo_id, user_id)
);

create index if not exists grupo_membros_user_idx on public.grupo_membros (user_id);

-- Controle de tentativas erradas de código (anti força-bruta). Ninguém acessa
-- pela API; só a função entrar_no_grupo mexe aqui.
create table if not exists public.convites_tentativas (
  user_id uuid primary key references auth.users (id) on delete cascade,
  falhas  int not null default 0,
  desde   timestamptz not null default now()
);

-- ---------------------------------------------------------------------
-- 2. GRUPO PESSOAL para quem já existe (idempotente: só quem ainda não
--    participa de nenhum grupo)
-- ---------------------------------------------------------------------

do $$
declare
  r record;
  g uuid;
begin
  for r in
    select u.id
      from auth.users u
     where not exists (select 1 from public.grupo_membros m where m.user_id = u.id)
  loop
    insert into public.grupos (nome, pessoal, criado_por)
    values ('Meu controle', true, r.id)
    returning id into g;

    insert into public.grupo_membros (grupo_id, user_id, papel)
    values (g, r.id, 'administrador');
  end loop;
end;
$$;

-- ---------------------------------------------------------------------
-- 3. grupo_id nas tabelas de dados + preenchimento do que já existe
-- ---------------------------------------------------------------------

alter table public.categorias        add column if not exists grupo_id uuid;
alter table public.lancamentos       add column if not exists grupo_id uuid;
alter table public.lancamentos_fixos add column if not exists grupo_id uuid;
alter table public.caixinhas         add column if not exists grupo_id uuid;

-- Cada linha antiga vai para o grupo pessoal de quem a criou.
update public.categorias t set grupo_id = (
  select m.grupo_id from public.grupo_membros m
    join public.grupos g on g.id = m.grupo_id
   where m.user_id = t.user_id and g.pessoal
   order by g.criado_em limit 1)
 where t.grupo_id is null;

update public.lancamentos t set grupo_id = (
  select m.grupo_id from public.grupo_membros m
    join public.grupos g on g.id = m.grupo_id
   where m.user_id = t.user_id and g.pessoal
   order by g.criado_em limit 1)
 where t.grupo_id is null;

update public.lancamentos_fixos t set grupo_id = (
  select m.grupo_id from public.grupo_membros m
    join public.grupos g on g.id = m.grupo_id
   where m.user_id = t.user_id and g.pessoal
   order by g.criado_em limit 1)
 where t.grupo_id is null;

update public.caixinhas t set grupo_id = (
  select m.grupo_id from public.grupo_membros m
    join public.grupos g on g.id = m.grupo_id
   where m.user_id = t.user_id and g.pessoal
   order by g.criado_em limit 1)
 where t.grupo_id is null;

alter table public.categorias        alter column grupo_id set not null;
alter table public.lancamentos       alter column grupo_id set not null;
alter table public.lancamentos_fixos alter column grupo_id set not null;
alter table public.caixinhas         alter column grupo_id set not null;

-- A chave de categorias passa a ser (grupo, id). user_id vira "quem criou"
-- (pode ficar null se a pessoa for apagada: os dados são do grupo, não dela).
alter table public.categorias drop constraint if exists categorias_pkey;
alter table public.categorias add primary key (grupo_id, id);

alter table public.categorias        alter column user_id drop not null;
alter table public.lancamentos       alter column user_id drop not null;
alter table public.lancamentos_fixos alter column user_id drop not null;
alter table public.caixinhas         alter column user_id drop not null;

alter table public.categorias        drop constraint if exists categorias_user_id_fkey;
alter table public.lancamentos       drop constraint if exists lancamentos_user_id_fkey;
alter table public.lancamentos_fixos drop constraint if exists lancamentos_fixos_user_id_fkey;
alter table public.caixinhas         drop constraint if exists caixinhas_user_id_fkey;

alter table public.categorias        add constraint categorias_user_id_fkey
  foreign key (user_id) references auth.users (id) on delete set null;
alter table public.lancamentos       add constraint lancamentos_user_id_fkey
  foreign key (user_id) references auth.users (id) on delete set null;
alter table public.lancamentos_fixos add constraint lancamentos_fixos_user_id_fkey
  foreign key (user_id) references auth.users (id) on delete set null;
alter table public.caixinhas         add constraint caixinhas_user_id_fkey
  foreign key (user_id) references auth.users (id) on delete set null;

-- Apagar o grupo apaga os dados dele.
alter table public.categorias        drop constraint if exists categorias_grupo_id_fkey;
alter table public.lancamentos       drop constraint if exists lancamentos_grupo_id_fkey;
alter table public.lancamentos_fixos drop constraint if exists lancamentos_fixos_grupo_id_fkey;
alter table public.caixinhas         drop constraint if exists caixinhas_grupo_id_fkey;

alter table public.categorias        add constraint categorias_grupo_id_fkey
  foreign key (grupo_id) references public.grupos (id) on delete cascade;
alter table public.lancamentos       add constraint lancamentos_grupo_id_fkey
  foreign key (grupo_id) references public.grupos (id) on delete cascade;
alter table public.lancamentos_fixos add constraint lancamentos_fixos_grupo_id_fkey
  foreign key (grupo_id) references public.grupos (id) on delete cascade;
alter table public.caixinhas         add constraint caixinhas_grupo_id_fkey
  foreign key (grupo_id) references public.grupos (id) on delete cascade;

-- Índices: agora por grupo.
drop index if exists public.lancamentos_user_data_idx;
drop index if exists public.lancamentos_user_categoria_idx;
drop index if exists public.lancamentos_user_fixo_idx;
drop index if exists public.lancamentos_fixos_user_tipo_dia_idx;
drop index if exists public.caixinhas_user_criado_idx;

create index if not exists lancamentos_grupo_data_idx
  on public.lancamentos (grupo_id, data desc);
create index if not exists lancamentos_grupo_categoria_idx
  on public.lancamentos (grupo_id, categoria_id);
create index if not exists lancamentos_grupo_fixo_idx
  on public.lancamentos (grupo_id, fixo_id, data desc) where fixo_id is not null;
create index if not exists lancamentos_fixos_grupo_tipo_dia_idx
  on public.lancamentos_fixos (grupo_id, tipo, dia_do_mes);
create index if not exists caixinhas_grupo_criado_idx
  on public.caixinhas (grupo_id, criado_em);

-- ---------------------------------------------------------------------
-- 4. FUNÇÕES DE APOIO ao RLS
--    security definer de propósito: elas leem grupo_membros sem passar pelo
--    RLS dele (senão a política consultaria a si mesma = recursão).
-- ---------------------------------------------------------------------

create or replace function public.eh_membro(p_grupo uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.grupo_membros m
     where m.grupo_id = p_grupo
       and m.user_id = (select auth.uid())
  );
$$;

create or replace function public.eh_admin(p_grupo uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.grupo_membros m
     where m.grupo_id = p_grupo
       and m.user_id = (select auth.uid())
       and m.papel = 'administrador'
  );
$$;

revoke execute on function public.eh_membro(uuid) from public, anon;
revoke execute on function public.eh_admin(uuid)  from public, anon;
grant  execute on function public.eh_membro(uuid) to authenticated;
grant  execute on function public.eh_admin(uuid)  to authenticated;

-- ---------------------------------------------------------------------
-- 5. SEGURANÇA (RLS)
-- ---------------------------------------------------------------------

alter table public.grupos              enable row level security;
alter table public.grupo_membros       enable row level security;
alter table public.convites_tentativas enable row level security;

-- Tabelas de dados: quem é membro do grupo lê, grava, altera e apaga.
-- No INSERT, user_id tem de ser o próprio usuário (ninguém assina por outro).
do $$
declare
  t text;
begin
  foreach t in array array['categorias', 'lancamentos', 'lancamentos_fixos', 'caixinhas']
  loop
    execute format('drop policy if exists %I on public.%I', t || ': somente o dono', t);
    execute format('drop policy if exists %I on public.%I', t || ': membros leem', t);
    execute format('drop policy if exists %I on public.%I', t || ': membros criam', t);
    execute format('drop policy if exists %I on public.%I', t || ': membros alteram', t);
    execute format('drop policy if exists %I on public.%I', t || ': membros apagam', t);

    execute format(
      'create policy %I on public.%I for select to authenticated
         using (public.eh_membro(grupo_id))',
      t || ': membros leem', t);
    execute format(
      'create policy %I on public.%I for insert to authenticated
         with check (public.eh_membro(grupo_id) and user_id = (select auth.uid()))',
      t || ': membros criam', t);
    execute format(
      'create policy %I on public.%I for update to authenticated
         using (public.eh_membro(grupo_id))
         with check (public.eh_membro(grupo_id))',
      t || ': membros alteram', t);
    execute format(
      'create policy %I on public.%I for delete to authenticated
         using (public.eh_membro(grupo_id))',
      t || ': membros apagam', t);
  end loop;
end;
$$;

-- grupos: membro lê (sem a coluna do código); só o administrador renomeia ou
-- apaga. Criar grupo, entrar e sair passam pelas funções da seção 7.
drop policy if exists "grupos: membros leem"       on public.grupos;
drop policy if exists "grupos: admin renomeia"     on public.grupos;
drop policy if exists "grupos: admin apaga"        on public.grupos;

create policy "grupos: membros leem"
  on public.grupos for select to authenticated
  using (public.eh_membro(id));

create policy "grupos: admin renomeia"
  on public.grupos for update to authenticated
  using (public.eh_admin(id))
  with check (public.eh_admin(id));

create policy "grupos: admin apaga"
  on public.grupos for delete to authenticated
  using (public.eh_admin(id));

-- Permissões por coluna: o código de convite nunca sai pela API direta
-- (só pela função obter_codigo_convite, que confere se é administrador).
revoke all on public.grupos from anon, authenticated;
grant select (id, nome, pessoal, criado_por, criado_em) on public.grupos to authenticated;
grant update (nome) on public.grupos to authenticated;
grant delete on public.grupos to authenticated;

-- grupo_membros e convites_tentativas: sem acesso direto pela API.
revoke all on public.grupo_membros       from anon, authenticated;
revoke all on public.convites_tentativas from anon, authenticated;

-- ---------------------------------------------------------------------
-- 6. CATEGORIAS PADRÃO (agora por GRUPO) e gatilho de novo usuário.
--    Mesma lista de lib/financeiro/models/categoria.dart. Se mudar uma,
--    mude a outra.
-- ---------------------------------------------------------------------

create or replace function public.semear_categorias(p_grupo uuid, p_user uuid)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.categorias (grupo_id, user_id, id, nome, tipo, cor, icone, ordem) values
    (p_grupo, p_user, 'salario',          'Salário',              'receita', '#22C55E', '💰', 1),
    (p_grupo, p_user, 'freelance',        'Freelance',            'receita', '#3B82F6', '💻', 2),
    (p_grupo, p_user, 'bonus',            'Bônus/Prêmio',         'receita', '#F59E0B', '🎁', 3),
    (p_grupo, p_user, 'outro_receita',    'Outro',                'receita', '#8B5CF6', '➕', 99),
    (p_grupo, p_user, 'resgate_caixinha', 'Resgate de caixinha',  'receita', '#0EA5E9', '🐷', 50),
    (p_grupo, p_user, 'alimentacao',      'Alimentação',          'despesa', '#F97316', '🍕', 1),
    (p_grupo, p_user, 'transporte',       'Transporte',           'despesa', '#EF4444', '🚗', 2),
    (p_grupo, p_user, 'habitacao',        'Habitação',            'despesa', '#EC4899', '🏠', 3),
    (p_grupo, p_user, 'saude',            'Saúde',                'despesa', '#06B6D4', '⚕️', 4),
    (p_grupo, p_user, 'educacao',         'Educação',             'despesa', '#3B82F6', '📚', 5),
    (p_grupo, p_user, 'lazer',            'Lazer',                'despesa', '#A855F7', '🎮', 6),
    (p_grupo, p_user, 'servicos',         'Serviços',             'despesa', '#14B8A6', '🔧', 7),
    (p_grupo, p_user, 'compras',          'Compras',              'despesa', '#06B6D4', '🛍️', 8),
    (p_grupo, p_user, 'outro_despesa',    'Outro',                'despesa', '#6B7280', '➖', 99),
    (p_grupo, p_user, 'aporte_caixinha',  'Caixinhas',            'despesa', '#0EA5E9', '🐷', 50)
  on conflict (grupo_id, id) do nothing;   -- nunca sobrescreve o que foi personalizado
$$;

revoke execute on function public.semear_categorias(uuid, uuid) from public, anon, authenticated;

-- Todo usuário novo (inclusive visitante) ganha o grupo pessoal + categorias.
create or replace function public.ao_criar_usuario()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_grupo uuid;
begin
  insert into public.grupos (nome, pessoal, criado_por)
  values ('Meu controle', true, new.id)
  returning id into v_grupo;

  insert into public.grupo_membros (grupo_id, user_id, papel)
  values (v_grupo, new.id, 'administrador');

  perform public.semear_categorias(v_grupo, new.id);
  return new;
end;
$$;

drop trigger if exists ao_criar_usuario on auth.users;
create trigger ao_criar_usuario
  after insert on auth.users
  for each row execute function public.ao_criar_usuario();

-- O gatilho roda como dono da função; ninguém precisa chamá-la pela API.
revoke execute on function public.ao_criar_usuario() from public, anon, authenticated;

-- A versão antiga (1 argumento) não serve mais.
drop function if exists public.semear_categorias(uuid);

-- Completa as categorias padrão dos grupos pessoais já existentes
-- (não sobrescreve nada).
select public.semear_categorias(g.id, g.criado_por) from public.grupos g where g.pessoal;

-- ---------------------------------------------------------------------
-- 7. FUNÇÕES DE GRUPO (todas security definer: conferem quem chama)
-- ---------------------------------------------------------------------

-- Cria um grupo novo; quem cria vira administrador. Máximo de 10 por pessoa.
create or replace function public.criar_grupo(p_nome text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid   uuid := auth.uid();
  v_nome  text := btrim(coalesce(p_nome, ''));
  v_grupo uuid;
begin
  if v_uid is null then
    raise exception 'Faça login para criar uma família';
  end if;
  if char_length(v_nome) not between 1 and 60 then
    raise exception 'Dê um nome de até 60 letras para a família';
  end if;
  if (select count(*) from public.grupo_membros where user_id = v_uid) >= 10 then
    raise exception 'Você já participa de 10 grupos (o limite)';
  end if;

  insert into public.grupos (nome, criado_por) values (v_nome, v_uid)
  returning id into v_grupo;

  insert into public.grupo_membros (grupo_id, user_id, papel)
  values (v_grupo, v_uid, 'administrador');

  perform public.semear_categorias(v_grupo, v_uid);
  return v_grupo;
end;
$$;

-- Garante que a pessoa tenha ao menos um grupo (ela pode ter saído de todos).
create or replace function public.garantir_grupo_pessoal()
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid   uuid := auth.uid();
  v_grupo uuid;
begin
  if v_uid is null then
    raise exception 'Faça login primeiro';
  end if;

  select m.grupo_id into v_grupo
    from public.grupo_membros m
   where m.user_id = v_uid
   order by m.entrou_em
   limit 1;

  if v_grupo is not null then
    return v_grupo;
  end if;

  insert into public.grupos (nome, pessoal, criado_por)
  values ('Meu controle', true, v_uid)
  returning id into v_grupo;

  insert into public.grupo_membros (grupo_id, user_id, papel)
  values (v_grupo, v_uid, 'administrador');

  perform public.semear_categorias(v_grupo, v_uid);
  return v_grupo;
end;
$$;

-- Lista os grupos da pessoa, com o papel dela e quantos membros há.
create or replace function public.meus_grupos()
returns table (id uuid, nome text, pessoal boolean, papel text, qtd_membros int)
language plpgsql
stable
security definer
set search_path = ''
as $$
#variable_conflict use_column
begin
  return query
    select g.id, g.nome, g.pessoal, m.papel,
           (select count(*)::int from public.grupo_membros x where x.grupo_id = g.id)
      from public.grupo_membros m
      join public.grupos g on g.id = m.grupo_id
     where m.user_id = (select auth.uid())
     order by g.pessoal desc, g.criado_em;
end;
$$;

-- Membros de um grupo (só quem é membro vê). Mostra o e-mail; visitante = null.
create or replace function public.membros_do_grupo(p_grupo uuid)
returns table (user_id uuid, email text, papel text, entrou_em timestamptz)
language plpgsql
stable
security definer
set search_path = ''
as $$
#variable_conflict use_column
begin
  if not public.eh_membro(p_grupo) then
    raise exception 'Você não faz parte desta família';
  end if;

  return query
    select m.user_id, u.email::text, m.papel, m.entrou_em
      from public.grupo_membros m
      join auth.users u on u.id = m.user_id
     where m.grupo_id = p_grupo
     order by (m.papel = 'administrador') desc, m.entrou_em;
end;
$$;

-- Código de convite: só o administrador. Cria um novo se não há, se venceu
-- ou se pediu para renovar. Vale 7 dias.
create or replace function public.obter_codigo_convite(
  p_grupo   uuid,
  p_renovar boolean default false
)
returns table (codigo text, expira_em timestamptz)
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_column
begin
  if not public.eh_admin(p_grupo) then
    raise exception 'Só quem administra a família pode ver o código de convite';
  end if;

  if p_renovar or not exists (
    select 1 from public.grupos g
     where g.id = p_grupo
       and g.codigo_convite is not null
       and g.codigo_expira_em > now()
  ) then
    update public.grupos
       set codigo_convite   = public.gerar_codigo_convite(),
           codigo_expira_em = now() + interval '7 days'
     where id = p_grupo;
  end if;

  return query
    select g.codigo_convite, g.codigo_expira_em
      from public.grupos g
     where g.id = p_grupo;
end;
$$;

-- Fecha o convite (o código deixa de funcionar).
create or replace function public.desativar_codigo_convite(p_grupo uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not public.eh_admin(p_grupo) then
    raise exception 'Só quem administra a família pode fechar o convite';
  end if;

  update public.grupos
     set codigo_convite = null, codigo_expira_em = null
   where id = p_grupo;
end;
$$;

-- Entrar com um código. Devolve o id do grupo, ou null se o código não vale
-- (a tentativa errada é contada: 5 erros bloqueiam por 15 minutos). Não usa
-- "raise" no erro de código porque isso desfaria a contagem.
create or replace function public.entrar_no_grupo(p_codigo text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid    uuid := auth.uid();
  v_codigo text := upper(btrim(coalesce(p_codigo, '')));
  v_grupo  uuid;
  v_falhas int;
  v_desde  timestamptz;
begin
  if v_uid is null then
    raise exception 'Faça login para entrar numa família';
  end if;

  select t.falhas, t.desde into v_falhas, v_desde
    from public.convites_tentativas t
   where t.user_id = v_uid;

  if found and v_falhas >= 5 and v_desde > now() - interval '15 minutes' then
    raise exception 'Muitos códigos errados. Espere alguns minutos e tente de novo.';
  end if;

  select g.id into v_grupo
    from public.grupos g
   where g.codigo_convite = v_codigo
     and g.codigo_expira_em > now();

  if v_grupo is null then
    insert into public.convites_tentativas as t (user_id, falhas, desde)
    values (v_uid, 1, now())
    on conflict (user_id) do update
      set falhas = case when t.desde > now() - interval '15 minutes'
                        then t.falhas + 1 else 1 end,
          desde  = case when t.desde > now() - interval '15 minutes'
                        then t.desde else now() end;
    return null;
  end if;

  if exists (select 1 from public.grupo_membros m
              where m.grupo_id = v_grupo and m.user_id = v_uid) then
    return v_grupo;   -- já era membro
  end if;

  if (select count(*) from public.grupo_membros where user_id = v_uid) >= 10 then
    raise exception 'Você já participa de 10 grupos (o limite)';
  end if;

  insert into public.grupo_membros (grupo_id, user_id, papel)
  values (v_grupo, v_uid, 'membro');

  delete from public.convites_tentativas where user_id = v_uid;
  return v_grupo;
end;
$$;

-- Sair do grupo. Se era o único administrador, o membro mais antigo herda.
-- Se era o único membro, o grupo (e os dados dele) é apagado.
create or replace function public.sair_do_grupo(p_grupo uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid      uuid := auth.uid();
  v_papel    text;
  v_herdeiro uuid;
begin
  select m.papel into v_papel
    from public.grupo_membros m
   where m.grupo_id = p_grupo and m.user_id = v_uid;

  if not found then
    raise exception 'Você não faz parte desta família';
  end if;

  if not exists (select 1 from public.grupo_membros m
                  where m.grupo_id = p_grupo and m.user_id <> v_uid) then
    delete from public.grupos where id = p_grupo;
    return;
  end if;

  if v_papel = 'administrador' and not exists (
    select 1 from public.grupo_membros m
     where m.grupo_id = p_grupo and m.user_id <> v_uid and m.papel = 'administrador'
  ) then
    select m.user_id into v_herdeiro
      from public.grupo_membros m
     where m.grupo_id = p_grupo and m.user_id <> v_uid
     order by m.entrou_em
     limit 1;

    update public.grupo_membros
       set papel = 'administrador'
     where grupo_id = p_grupo and user_id = v_herdeiro;
  end if;

  delete from public.grupo_membros where grupo_id = p_grupo and user_id = v_uid;
end;
$$;

-- Administrador remove outro membro.
create or replace function public.remover_membro(p_grupo uuid, p_user uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not public.eh_admin(p_grupo) then
    raise exception 'Só quem administra a família pode remover membros';
  end if;
  if p_user = auth.uid() then
    raise exception 'Para sair da família use "Sair da família"';
  end if;

  delete from public.grupo_membros where grupo_id = p_grupo and user_id = p_user;

  if not found then
    raise exception 'Essa pessoa não faz parte da família';
  end if;
end;
$$;

-- Administrador muda o papel de um membro (nunca deixa o grupo sem administrador).
create or replace function public.definir_papel(p_grupo uuid, p_user uuid, p_papel text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not public.eh_admin(p_grupo) then
    raise exception 'Só quem administra a família pode mudar papéis';
  end if;
  if p_papel not in ('administrador', 'membro') then
    raise exception 'Papel inválido';
  end if;

  if p_papel = 'membro' and not exists (
    select 1 from public.grupo_membros m
     where m.grupo_id = p_grupo and m.user_id <> p_user and m.papel = 'administrador'
  ) then
    raise exception 'A família precisa de pelo menos um administrador';
  end if;

  update public.grupo_membros
     set papel = p_papel
   where grupo_id = p_grupo and user_id = p_user;

  if not found then
    raise exception 'Essa pessoa não faz parte da família';
  end if;
end;
$$;

revoke execute on function public.gerar_codigo_convite()                  from public, anon, authenticated;
revoke execute on function public.criar_grupo(text)                       from public, anon;
revoke execute on function public.garantir_grupo_pessoal()                from public, anon;
revoke execute on function public.meus_grupos()                           from public, anon;
revoke execute on function public.membros_do_grupo(uuid)                  from public, anon;
revoke execute on function public.obter_codigo_convite(uuid, boolean)     from public, anon;
revoke execute on function public.desativar_codigo_convite(uuid)          from public, anon;
revoke execute on function public.entrar_no_grupo(text)                   from public, anon;
revoke execute on function public.sair_do_grupo(uuid)                     from public, anon;
revoke execute on function public.remover_membro(uuid, uuid)              from public, anon;
revoke execute on function public.definir_papel(uuid, uuid, text)         from public, anon;

grant execute on function public.criar_grupo(text)                       to authenticated;
grant execute on function public.garantir_grupo_pessoal()                to authenticated;
grant execute on function public.meus_grupos()                           to authenticated;
grant execute on function public.membros_do_grupo(uuid)                  to authenticated;
grant execute on function public.obter_codigo_convite(uuid, boolean)     to authenticated;
grant execute on function public.desativar_codigo_convite(uuid)          to authenticated;
grant execute on function public.entrar_no_grupo(text)                   to authenticated;
grant execute on function public.sair_do_grupo(uuid)                     to authenticated;
grant execute on function public.remover_membro(uuid, uuid)              to authenticated;
grant execute on function public.definir_papel(uuid, uuid, text)         to authenticated;

-- ---------------------------------------------------------------------
-- 8. CAIXINHAS: mesmas funções de antes, agora gravando o grupo da caixinha.
--    Continuam com os direitos de quem chama (o RLS vale: só membro mexe).
-- ---------------------------------------------------------------------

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
  v_nome  text;
  v_grupo uuid;
begin
  if p_valor is null or p_valor <= 0 then
    raise exception 'Informe um valor maior que zero';
  end if;

  update public.caixinhas
     set saldo_atual = saldo_atual + p_valor
   where id = p_caixinha_id
  returning nome, grupo_id into v_nome, v_grupo;

  if not found then
    raise exception 'Caixinha não encontrada';
  end if;

  insert into public.categorias (grupo_id, id, nome, tipo, cor, icone, ordem)
  values (v_grupo, 'aporte_caixinha', 'Caixinhas', 'despesa', '#0EA5E9', '🐷', 50)
  on conflict (grupo_id, id) do nothing;

  insert into public.lancamentos (grupo_id, categoria_id, valor, tipo, descricao, caixinha_id)
  values (v_grupo, 'aporte_caixinha', p_valor, 'despesa',
          coalesce(nullif(btrim(p_descricao), ''), 'Aporte: ' || v_nome),
          p_caixinha_id);
end;
$$;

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
  v_grupo uuid;
begin
  if p_valor is null or p_valor <= 0 then
    raise exception 'Informe um valor maior que zero';
  end if;

  select nome, saldo_atual, grupo_id into v_nome, v_saldo, v_grupo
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

  insert into public.categorias (grupo_id, id, nome, tipo, cor, icone, ordem)
  values (v_grupo, 'resgate_caixinha', 'Resgate de caixinha', 'receita', '#0EA5E9', '🐷', 50)
  on conflict (grupo_id, id) do nothing;

  insert into public.lancamentos (grupo_id, categoria_id, valor, tipo, descricao, caixinha_id)
  values (v_grupo, 'resgate_caixinha', p_valor, 'receita',
          coalesce(nullif(btrim(p_descricao), ''), 'Resgate: ' || v_nome),
          p_caixinha_id);
end;
$$;

create or replace function public.encerrar_caixinha(p_caixinha_id uuid)
returns void
language plpgsql
set search_path = ''
as $$
declare
  v_nome  text;
  v_saldo numeric;
  v_grupo uuid;
begin
  select nome, saldo_atual, grupo_id into v_nome, v_saldo, v_grupo
    from public.caixinhas
   where id = p_caixinha_id
     for update;

  if not found then
    raise exception 'Caixinha não encontrada';
  end if;

  if v_saldo > 0 then
    insert into public.categorias (grupo_id, id, nome, tipo, cor, icone, ordem)
    values (v_grupo, 'resgate_caixinha', 'Resgate de caixinha', 'receita', '#0EA5E9', '🐷', 50)
    on conflict (grupo_id, id) do nothing;

    insert into public.lancamentos (grupo_id, categoria_id, valor, tipo, descricao, caixinha_id)
    values (v_grupo, 'resgate_caixinha', v_saldo, 'receita', 'Encerramento: ' || v_nome, p_caixinha_id);
  end if;

  delete from public.caixinhas where id = p_caixinha_id;
end;
$$;

revoke execute on function public.aportar_caixinha(uuid, numeric, text)   from public, anon;
revoke execute on function public.resgatar_caixinha(uuid, numeric, text)  from public, anon;
revoke execute on function public.encerrar_caixinha(uuid)                 from public, anon;
grant  execute on function public.aportar_caixinha(uuid, numeric, text)   to authenticated;
grant  execute on function public.resgatar_caixinha(uuid, numeric, text)  to authenticated;
grant  execute on function public.encerrar_caixinha(uuid)                 to authenticated;
