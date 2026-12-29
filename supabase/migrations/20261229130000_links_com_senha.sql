-- Links com botão de copiar, liga/desliga e senha.
-- Os links antigos guardavam só o hash do endereço, que não dá para copiar de
-- novo, então são apagados aqui e precisam ser recriados no app.

delete from public.links_compartilhados;

alter table public.links_compartilhados
  drop column token_hash,
  drop column revogado_em,
  add column token         text not null unique,
  add column senha_hash    text not null,
  add column ativo         boolean not null default true,
  add column tentativas    smallint not null default 0,
  add column bloqueado_ate timestamptz;

drop function public.criar_link(text, boolean);
drop function public.dados_compartilhados(text);

-- Embaralha a senha (bcrypt). Recusa senhas curtas demais.
create function public.embaralhar_senha(p_senha text)
returns text
language plpgsql
security invoker
set search_path = ''
as $$
begin
  if p_senha is null or length(p_senha) < 6 or octet_length(p_senha) > 72 then
    raise exception 'A senha precisa ter de 6 a 72 caracteres.';
  end if;
  return extensions.crypt(p_senha, extensions.gen_salt('bf', 10));
end;
$$;

create function public.criar_link(p_nome text, p_senha text, p_mostrar_obs boolean default false)
returns void
language plpgsql
security invoker
set search_path = ''
as $$
begin
  insert into public.links_compartilhados (nome, token, senha_hash, mostrar_obs)
  values (
    p_nome,
    encode(extensions.gen_random_bytes(24), 'hex'),
    public.embaralhar_senha(p_senha),
    p_mostrar_obs
  );
end;
$$;

-- Troca a senha. A regra "dono" garante que só o dono do link consegue.
create function public.trocar_senha_link(p_id uuid, p_senha text)
returns void
language plpgsql
security invoker
set search_path = ''
as $$
begin
  update public.links_compartilhados
  set senha_hash = public.embaralhar_senha(p_senha), tentativas = 0, bloqueado_ate = null
  where id = p_id;
  if not found then
    raise exception 'Link não encontrado.';
  end if;
end;
$$;

-- Leitura pelo link. Devolve sempre um "estado": ok, invalido, senha ou bloqueado.
-- Cinco senhas erradas seguidas bloqueiam o link por 15 minutos.
create function public.dados_compartilhados(p_token text, p_senha text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_link public.links_compartilhados;
begin
  -- "for update" faz tentativas simultâneas esperarem, para nenhuma escapar da contagem.
  select * into v_link
  from public.links_compartilhados
  where token = p_token and ativo
  for update;

  if not found then
    return jsonb_build_object('estado', 'invalido');
  end if;

  if v_link.bloqueado_ate > now() then
    return jsonb_build_object('estado', 'bloqueado');
  end if;

  if extensions.crypt(coalesce(p_senha, ''), v_link.senha_hash) <> v_link.senha_hash then
    if v_link.tentativas + 1 >= 5 then
      update public.links_compartilhados
      set tentativas = 0, bloqueado_ate = now() + interval '15 minutes'
      where id = v_link.id;
      return jsonb_build_object('estado', 'bloqueado');
    end if;
    update public.links_compartilhados
    set tentativas = v_link.tentativas + 1
    where id = v_link.id;
    return jsonb_build_object('estado', 'senha');
  end if;

  update public.links_compartilhados
  set ultimo_acesso = now(), tentativas = 0, bloqueado_ate = null
  where id = v_link.id;

  return jsonb_build_object(
    'estado', 'ok',
    'mostrar_obs', v_link.mostrar_obs,
    'ajustes', (
      select to_jsonb(a) - 'user_id' - 'palavras_medicacao'
      from public.ajustes a where a.user_id = v_link.user_id),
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

revoke execute on function public.embaralhar_senha(text) from public, anon;
revoke execute on function public.criar_link(text, text, boolean) from public, anon;
revoke execute on function public.trocar_senha_link(uuid, text) from public, anon;
revoke execute on function public.dados_compartilhados(text, text) from public;
grant execute on function public.embaralhar_senha(text) to authenticated;
grant execute on function public.criar_link(text, text, boolean) to authenticated;
grant execute on function public.trocar_senha_link(uuid, text) to authenticated;
grant execute on function public.dados_compartilhados(text, text) to anon, authenticated;

notify pgrst, 'reload schema';
