-- Diário de Dor: estrutura inicial do banco.
-- Este arquivo só descreve tabelas e regras de acesso. Nenhum dado de saúde fica no repositório.

create extension if not exists pgcrypto with schema extensions;

-- Um registro por dia, por pessoa.
create table public.registros (
  id               uuid primary key default gen_random_uuid(),
  user_id          uuid not null default auth.uid() references auth.users (id) on delete cascade,
  data             date not null,
  dor_maxima       smallint check (dor_maxima between 0 and 10),
  dor_treino       smallint check (dor_treino between 0 and 10),  -- vazio = não treinou
  dipirona_mg      integer not null default 0 check (dipirona_mg >= 0),
  sono_inadequado  boolean not null default false,
  muito_tempo_em_pe boolean not null default false,
  estresse_alto    boolean not null default false,
  dia_atipico      boolean not null default false,
  contratura       boolean not null default false,
  contexto         text[] not null default '{}',                  -- vários por dia
  ultracet         boolean not null default false,
  diclofenaco      boolean not null default false,
  dorflex          boolean not null default false,
  obs              text not null default '',
  origem           text not null default 'app' check (origem in ('app', 'importacao')),
  criado_em        timestamptz not null default now(),
  atualizado_em    timestamptz not null default now(),          -- definido pelo app; vale a edição mais recente
  unique (user_id, data)
);

-- Preferências e parâmetros das análises.
create table public.ajustes (
  user_id            uuid primary key default auth.uid() references auth.users (id) on delete cascade,
  horario_lembrete   time not null default '21:00',
  janela_curta       smallint not null default 7,
  janela_longa       smallint not null default 28,
  treinos_curta      smallint not null default 5,
  treinos_longa      smallint not null default 20,
  densidade_dias     smallint not null default 14,
  palavras_medicacao text not null default '',  -- preenchido pelo próprio usuário no app
  atualizado_em      timestamptz not null default now()
);

-- Links só leitura para médico, fisio etc. O token em si nunca é guardado, só o hash.
create table public.links_compartilhados (
  id             uuid primary key default gen_random_uuid(),
  user_id        uuid not null default auth.uid() references auth.users (id) on delete cascade,
  nome           text not null,
  token_hash     text not null unique,
  mostrar_obs    boolean not null default false,
  criado_em      timestamptz not null default now(),
  ultimo_acesso  timestamptz,
  revogado_em    timestamptz
);

-- Regras de acesso: cada pessoa só vê e altera o que é seu.
alter table public.registros enable row level security;
alter table public.ajustes enable row level security;
alter table public.links_compartilhados enable row level security;

create policy "dono" on public.registros
  for all to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

create policy "dono" on public.ajustes
  for all to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

create policy "dono" on public.links_compartilhados
  for all to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

-- Cria um link e devolve o token uma única vez.
create function public.criar_link(p_nome text, p_mostrar_obs boolean default false)
returns text
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_token text := encode(extensions.gen_random_bytes(24), 'hex');
begin
  insert into public.links_compartilhados (nome, token_hash, mostrar_obs)
  values (p_nome, encode(extensions.digest(v_token, 'sha256'), 'hex'), p_mostrar_obs);
  return v_token;
end;
$$;

-- Leitura pelo link: só funciona com token válido e não revogado.
create function public.dados_compartilhados(p_token text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_link public.links_compartilhados;
begin
  select * into v_link
  from public.links_compartilhados
  where token_hash = encode(extensions.digest(p_token, 'sha256'), 'hex')
    and revogado_em is null;

  if not found then
    return null;
  end if;

  update public.links_compartilhados set ultimo_acesso = now() where id = v_link.id;

  return jsonb_build_object(
    'ajustes', (select to_jsonb(a) - 'user_id' from public.ajustes a where a.user_id = v_link.user_id),
    'registros', coalesce((
      select jsonb_agg(
        case when v_link.mostrar_obs then to_jsonb(r) - 'user_id'
             else to_jsonb(r) - 'user_id' - 'obs' end
        order by r.data)
      from public.registros r
      where r.user_id = v_link.user_id), '[]'::jsonb)
  );
end;
$$;

revoke execute on function public.dados_compartilhados(text) from public;
grant execute on function public.dados_compartilhados(text) to anon, authenticated;
revoke execute on function public.criar_link(text, boolean) from public, anon;
grant execute on function public.criar_link(text, boolean) to authenticated;
