-- Central de Documentos FAF: numeração de ofícios e arquivo de PDFs.
-- Rodar uma vez no SQL Editor do Supabase do Urano. Antes, trocar a senha (última linha).
-- As tabelas ficam com RLS ligado e sem políticas: ninguém lê nem grava direto.
-- Tudo passa pelas funções abaixo, que exigem a senha da central.

create extension if not exists pgcrypto;

create table if not exists documentos_config (chave text primary key, valor text not null);
create table if not exists documentos_numeracao (setor text not null, ano int not null, ultimo int not null default 0, primary key (setor, ano));
create table if not exists documentos_arquivo (
  id bigint generated always as identity primary key,
  criado timestamptz not null default now(),
  tipo text not null, nome text not null, pdf bytea not null
);
alter table documentos_config enable row level security;
alter table documentos_numeracao enable row level security;
alter table documentos_arquivo enable row level security;

create or replace function documentos_checa(p_pin text) returns void
language plpgsql stable security definer set search_path = public, extensions as $$
begin
  if not exists (select 1 from documentos_config where chave = 'pin' and valor = crypt(coalesce(p_pin,''), valor)) then
    raise exception 'senha inválida' using errcode = '28P01';
  end if;
end $$;

-- Próximo número sem reservar (só para mostrar na tela).
create or replace function documentos_proximo_oficio(p_pin text, p_setor text, p_ano int) returns int
language plpgsql stable security definer set search_path = public, extensions as $$
begin
  perform documentos_checa(p_pin);
  return coalesce((select ultimo from documentos_numeracao where setor = upper(p_setor) and ano = p_ano), 0) + 1;
end $$;

-- Reserva o número de forma atômica: dois downloads ao mesmo tempo nunca recebem o mesmo número.
create or replace function documentos_reservar_oficio(p_pin text, p_setor text, p_ano int) returns int
language plpgsql volatile security definer set search_path = public, extensions as $$
declare n int;
begin
  perform documentos_checa(p_pin);
  insert into documentos_numeracao (setor, ano, ultimo) values (upper(p_setor), p_ano, 1)
  on conflict (setor, ano) do update set ultimo = documentos_numeracao.ultimo + 1
  returning ultimo into n;
  return n;
end $$;

create or replace function documentos_arquivar(p_pin text, p_tipo text, p_nome text, p_pdf text) returns bigint
language plpgsql volatile security definer set search_path = public, extensions as $$
declare i bigint;
begin
  perform documentos_checa(p_pin);
  if length(p_pdf) > 15000000 then raise exception 'arquivo grande demais'; end if;
  insert into documentos_arquivo (tipo, nome, pdf) values (left(p_tipo,80), left(p_nome,200), decode(p_pdf, 'base64'))
  returning id into i;
  return i;
end $$;

create or replace function documentos_listar(p_pin text, p_limite int default 40)
returns table (id bigint, criado timestamptz, tipo text, nome text)
language plpgsql stable security definer set search_path = public, extensions as $$
begin
  perform documentos_checa(p_pin);
  return query select a.id, a.criado, a.tipo, a.nome from documentos_arquivo a order by a.criado desc limit least(greatest(p_limite,1),200);
end $$;

create or replace function documentos_baixar(p_pin text, p_id bigint) returns text
language plpgsql stable security definer set search_path = public, extensions as $$
begin
  perform documentos_checa(p_pin);
  return (select encode(pdf, 'base64') from documentos_arquivo where id = p_id);
end $$;

revoke all on function documentos_checa(text) from public, anon, authenticated;
revoke all on function documentos_proximo_oficio(text,text,int), documentos_reservar_oficio(text,text,int),
  documentos_arquivar(text,text,text,text), documentos_listar(text,int), documentos_baixar(text,bigint) from public;
grant execute on function documentos_proximo_oficio(text,text,int), documentos_reservar_oficio(text,text,int),
  documentos_arquivar(text,text,text,text), documentos_listar(text,int), documentos_baixar(text,bigint) to anon, authenticated;

-- Jogos com a cidade do estádio (só leitura), usados pelas escalas e pela tabela detalhada.
create or replace function public.documentos_jogos(p_competicao text)
returns table (rodada text, fase text, data text, hora text, mandante text, visitante text, estadio text, cidade text)
language sql stable security definer set search_path = public as $$
  select m.round, m.phase, m.date, m.time,
         coalesce(h.short_name, m.home_club_id), coalesce(a.short_name, m.away_club_id),
         s.name, ci.name
  from matches m
  join competitions c on c.id = m.competition_id and c.active and c.deleted_at is null
  left join clubs h on h.id = m.home_club_id
  left join clubs a on a.id = m.away_club_id
  left join stadiums s on s.id = m.stadium_id
  left join cities ci on ci.id = s.city_id
  where m.competition_id = p_competicao;
$$;
revoke all on function public.documentos_jogos(text) from public;
grant execute on function public.documentos_jogos(text) to anon, authenticated;

-- Assinaturas digitalizadas da Diretoria: só saem para quem tem a senha da central.
create table if not exists documentos_assinaturas (nome text primary key, png bytea not null);
alter table documentos_assinaturas enable row level security;
create or replace function documentos_assinatura(p_pin text, p_nome text) returns text
language plpgsql stable security definer set search_path = public, extensions as $$
begin
  perform documentos_checa(p_pin);
  return (select encode(png,'base64') from documentos_assinaturas where nome = p_nome);
end $$;
revoke all on function documentos_assinatura(text,text) from public;
grant execute on function documentos_assinatura(text,text) to anon, authenticated;
-- As imagens são carregadas à parte (não ficam neste repositório público):
-- insert into documentos_assinaturas (nome, png) values ('Nome', decode('<png em base64>','base64'));

-- Senha da central (troque 'TROQUE-ESTA-SENHA' antes de rodar):
insert into documentos_config (chave, valor) values ('pin', crypt('TROQUE-ESTA-SENHA', gen_salt('bf')))
on conflict (chave) do update set valor = excluded.valor;
