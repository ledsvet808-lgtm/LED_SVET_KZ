-- LED_SVET: schema for the private administrator cabinet
-- Run this in Supabase SQL Editor after creating a Supabase project.

create table if not exists public.admin_users (
  user_id uuid primary key references auth.users(id) on delete cascade,
  created_at timestamptz not null default now()
);

create table if not exists public.products (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  category text not null default '',
  price numeric(12,2),
  sizes text[] not null default '{}',
  image_url text,
  active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.admin_users enable row level security;
alter table public.products enable row level security;

create or replace function public.is_led_svet_admin()
returns boolean
language sql stable security definer
set search_path = public
as $$
  select exists (select 1 from public.admin_users where user_id = auth.uid());
$$;

drop policy if exists "admin can read own admin row" on public.admin_users;
create policy "admin can read own admin row" on public.admin_users
for select to authenticated using (user_id = auth.uid());

drop policy if exists "public can read active products" on public.products;
create policy "public can read active products" on public.products
for select to anon, authenticated using (active = true or public.is_led_svet_admin());

drop policy if exists "admins manage products" on public.products;
create policy "admins manage products" on public.products
for all to authenticated using (public.is_led_svet_admin())
with check (public.is_led_svet_admin());

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('product-images', 'product-images', true, 10485760, array['image/jpeg','image/png','image/webp'])
on conflict (id) do update set public = true;

drop policy if exists "public can view product photos" on storage.objects;
create policy "public can view product photos" on storage.objects
for select to anon, authenticated using (bucket_id = 'product-images');

drop policy if exists "admins upload product photos" on storage.objects;
create policy "admins upload product photos" on storage.objects
for insert to authenticated with check (bucket_id = 'product-images' and public.is_led_svet_admin());

drop policy if exists "admins update product photos" on storage.objects;
create policy "admins update product photos" on storage.objects
for update to authenticated using (bucket_id = 'product-images' and public.is_led_svet_admin())
with check (bucket_id = 'product-images' and public.is_led_svet_admin());

drop policy if exists "admins delete product photos" on storage.objects;
create policy "admins delete product photos" on storage.objects
for delete to authenticated using (bucket_id = 'product-images' and public.is_led_svet_admin());

-- SET UP THE ADMIN LOGIN:
-- 1) In Supabase Dashboard > Authentication > Users, create the phone/password user:
--    +77064136273. Configure phone auth/SMS provider if Supabase requires it.
-- 2) Copy that user's UUID from the Users list.
-- 3) Run this, replacing YOUR_AUTH_USER_UUID with the UUID:
--    insert into public.admin_users (user_id) values ('YOUR_AUTH_USER_UUID');
-- Never expose a service_role key in website code.
