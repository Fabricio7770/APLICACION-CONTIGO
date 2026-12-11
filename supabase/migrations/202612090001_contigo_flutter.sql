-- CONTIGO: mejoras para la app Flutter y el panel de operador.
-- Ejecutar en Supabase > SQL Editor (despues de 202612070001_contigo.sql).

-- 1. Perfiles con datos y rol ------------------------------------------------
alter table public.profiles
  add column if not exists full_name text,
  add column if not exists phone text,
  add column if not exists role text not null default 'user';

alter table public.profiles drop constraint if exists profiles_role_check;
alter table public.profiles
  add constraint profiles_role_check check (role in ('user','operator','admin'));

create or replace function public.is_operator()
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.profiles
    where id = (select auth.uid()) and role in ('operator','admin')
  );
$$;

-- Nadie puede cambiarse el rol a si mismo desde la app (solo desde el SQL Editor / service role).
create or replace function public.protect_profile_role()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.role is distinct from old.role and (select auth.uid()) is not null then
    raise exception 'No se permite cambiar el rol desde la aplicacion';
  end if;
  return new;
end;
$$;
drop trigger if exists protect_role on public.profiles;
create trigger protect_role before update on public.profiles
for each row execute procedure public.protect_profile_role();

drop policy if exists "operator reads profiles" on public.profiles;
create policy "operator reads profiles" on public.profiles
  for select to authenticated using (public.is_operator());

-- 2. Contactos de confianza --------------------------------------------------
create table if not exists public.contacts (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  name text not null check (char_length(name) between 1 and 80),
  phone text not null check (char_length(phone) between 5 and 20),
  relationship text,
  created_at timestamptz not null default now()
);
create index if not exists contacts_user_idx on public.contacts(user_id);
alter table public.contacts enable row level security;

drop policy if exists "owner manages contacts" on public.contacts;
create policy "owner manages contacts" on public.contacts
  for all to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

-- 3. Alertas con estado de atencion -------------------------------------------
alter table public.alerts
  add column if not exists attention_status text not null default 'active',
  add column if not exists attended_by uuid references auth.users(id),
  add column if not exists attended_at timestamptz,
  add column if not exists notes text;

alter table public.alerts drop constraint if exists alerts_attention_status_check;
alter table public.alerts
  add constraint alerts_attention_status_check
  check (attention_status in ('active','in_progress','attended'));
create index if not exists alerts_status_created_idx on public.alerts(attention_status, created_at desc);

drop policy if exists "operator reads all alerts" on public.alerts;
create policy "operator reads all alerts" on public.alerts
  for select to authenticated using (public.is_operator());

drop policy if exists "operator updates alerts" on public.alerts;
create policy "operator updates alerts" on public.alerts
  for update to authenticated
  using (public.is_operator()) with check (public.is_operator());

-- 4. Operadores pueden escuchar el audio --------------------------------------
drop policy if exists "operator reads alert audio" on storage.objects;
create policy "operator reads alert audio" on storage.objects
  for select to authenticated
  using (bucket_id = 'alert-audio' and public.is_operator());

-- 5. Tiempo real --------------------------------------------------------------
do $$ begin
  alter publication supabase_realtime add table public.alerts;
exception when duplicate_object then null; end $$;

-- 6. Para volver operador a un usuario (reemplaza el correo):
-- update public.profiles set role = 'operator' where email = 'operador@correo.com';
