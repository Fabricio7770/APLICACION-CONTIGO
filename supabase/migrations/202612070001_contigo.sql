create extension if not exists pgcrypto with schema extensions;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email text not null,
  created_at timestamptz not null default now()
);

create table if not exists public.alerts (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  latitude double precision,
  longitude double precision,
  contacts jsonb not null default '[]'::jsonb,
  audio_path text,
  status text not null default 'received' check (status in ('received','notified','failed')),
  created_at timestamptz not null default now()
);

alter table public.profiles enable row level security;
alter table public.alerts enable row level security;

create policy "profile owner reads own profile" on public.profiles
  for select to authenticated using (id = (select auth.uid()));
create policy "profile owner updates own profile" on public.profiles
  for update to authenticated using (id = (select auth.uid())) with check (id = (select auth.uid()));
create policy "user reads own alerts" on public.alerts
  for select to authenticated using (user_id = (select auth.uid()));
create policy "user inserts own alerts" on public.alerts
  for insert to authenticated with check (user_id = (select auth.uid()));

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('alert-audio', 'alert-audio', false, 10485760, array['audio/mp4','audio/m4a','audio/aac'])
on conflict (id) do nothing;

create policy "owner uploads alert audio" on storage.objects
  for insert to authenticated with check (bucket_id = 'alert-audio' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy "owner reads alert audio" on storage.objects
  for select to authenticated using (bucket_id = 'alert-audio' and (storage.foldername(name))[1] = (select auth.uid())::text);

create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles (id, email) values (new.id, new.email);
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
for each row execute procedure public.handle_new_user();
