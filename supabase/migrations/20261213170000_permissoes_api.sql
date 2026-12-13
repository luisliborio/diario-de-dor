-- Projetos novos do Supabase não liberam tabelas para a API automaticamente
-- (https://supabase.com/changelog/45329). Aqui liberamos de forma explícita.
-- As regras de acesso (row level security) continuam valendo: cada pessoa
-- só vê e altera o que é seu, e o visitante anônimo não lê nenhuma tabela.

grant usage on schema public to anon, authenticated;

grant select, insert, update, delete on table
  public.registros,
  public.ajustes,
  public.links_compartilhados
to authenticated;
