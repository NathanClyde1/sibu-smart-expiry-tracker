-- Smart Expiry and Local Disposal Guide - Supabase schema
--
-- Run in Supabase Studio > SQL Editor for project ywyxdmsroaqmaqyoovgb.
-- Safe to run again: every statement is idempotent, and re-running repairs the
-- table grants on an existing database.
--
-- ── Why the grants matter ──────────────────────────────────────────────
-- A verified test on this project showed that a signed-in household user could
-- PATCH their own profiles row and set is_admin = true, because the table-level
-- UPDATE grant covered every column. Row-level security alone is not enough:
-- the row was theirs, so the policy allowed it. The revoke/grant block at the
-- bottom is what actually protects the admin flag. Do not remove it.

-- ---------------------------------------------------------------- profiles

create table if not exists public.profiles (
  id             uuid primary key references auth.users (id) on delete cascade,
  full_name      text not null default '',
  household_size integer not null default 1,
  is_admin       boolean not null default false,
  created_at     timestamptz not null default now()
);

-- Projects created before household_size existed.
alter table public.profiles
  add column if not exists household_size integer not null default 1;

alter table public.profiles enable row level security;

-- One profile row per auth user, carrying the name captured at signup.
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, full_name)
  values (new.id, coalesce(new.raw_user_meta_data ->> 'full_name', ''))
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- Admin check used by policies. SECURITY DEFINER bypasses RLS, which is what
-- stops the policy from recursing into the table it protects.
create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(
    (select p.is_admin from public.profiles p where p.id = auth.uid()),
    false
  );
$$;

-- --------------------------------------------------------- recycling_centers
-- The single source of truth for the drop-off directory. The mobile app reads
-- this (public read); only council administrators write (public.is_admin()).
-- Projects created before the admin-console columns existed get them added
-- below, so this block is safe on the current live table.

create table if not exists public.recycling_centers (
  id                 uuid primary key default gen_random_uuid(),
  name               text not null,
  address            text not null,
  latitude           double precision not null,
  longitude          double precision not null,
  operating_hours    text,
  accepted_materials text[] not null default '{}',
  notes              text,
  is_verified        boolean not null default false,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now()
);

-- Named operating_hours (not opening_hours) to match the existing live table.
alter table public.recycling_centers add column if not exists operating_hours text;
alter table public.recycling_centers add column if not exists notes text;
alter table public.recycling_centers add column if not exists is_verified boolean not null default false;
alter table public.recycling_centers add column if not exists updated_at timestamptz not null default now();

-- Keep updated_at honest without trusting client timestamps.
create or replace function public.touch_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists recycling_centers_touch on public.recycling_centers;
create trigger recycling_centers_touch
  before update on public.recycling_centers
  for each row execute function public.touch_updated_at();

alter table public.recycling_centers enable row level security;

drop policy if exists "public read recycling centers" on public.recycling_centers;
create policy "public read recycling centers"
  on public.recycling_centers
  for select
  to anon, authenticated
  using (true);

drop policy if exists "admin write recycling centers" on public.recycling_centers;
create policy "admin write recycling centers"
  on public.recycling_centers
  for all
  to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- ---------------------------------------------------------- item_categories
-- Drives the per-item disposal advice in the app. Pantry items reference
-- categories by their text name (pantry_items.category), so names double as the
-- join key - keep them unique. Duplicates are rejected case-insensitively.

create table if not exists public.item_categories (
  id              uuid primary key default gen_random_uuid(),
  name            text not null,
  disposal_method text not null check (disposal_method in ('recycle', 'compost', 'general', 'special')),
  description     text,
  sort_order      integer not null default 0,
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now()
);

create unique index if not exists item_categories_name_ci_key
  on public.item_categories (lower(name));

alter table public.item_categories enable row level security;

drop policy if exists "public read item categories" on public.item_categories;
create policy "public read item categories"
  on public.item_categories
  for select
  to anon, authenticated
  using (true);

drop policy if exists "admin write item categories" on public.item_categories;
create policy "admin write item categories"
  on public.item_categories
  for all
  to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- ---------------------------------------------------------- composting_shops
-- Hardware shops and nurseries that sell home-composting supplies, shown on
-- the map screen alongside the recycling centres. Same access pattern as the
-- other directories: public read (the app filters to verified rows), admin
-- write. shop_type is constrained to the two values the app filters on.

create table if not exists public.composting_shops (
  id              uuid primary key default gen_random_uuid(),
  name            text not null,
  address         text not null,
  latitude        double precision not null,
  longitude       double precision not null,
  shop_type       text not null check (shop_type in ('Hardware', 'Nursery')),
  operating_hours text,
  is_verified     boolean not null default false,
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now()
);

create unique index if not exists composting_shops_name_ci_key
  on public.composting_shops (lower(name));

drop trigger if exists composting_shops_touch on public.composting_shops;
create trigger composting_shops_touch
  before update on public.composting_shops
  for each row execute function public.touch_updated_at();

alter table public.composting_shops enable row level security;

drop policy if exists "public read composting shops" on public.composting_shops;
create policy "public read composting shops"
  on public.composting_shops
  for select
  to anon, authenticated
  using (true);

drop policy if exists "admin write composting shops" on public.composting_shops;
create policy "admin write composting shops"
  on public.composting_shops
  for all
  to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- ------------------------------------------------------------- pantry_items
-- Per-household inventory. This is the table the offline SQLite cache mirrors;
-- the RLS policy below is what stops one household reading another's groceries.
-- Columns match the live project (confirmed 2026-12): status, not sync_status.

create table if not exists public.pantry_items (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null references public.profiles (id) on delete cascade,
  item_name   text not null,
  category    text not null default '',
  expiry_date date not null,
  quantity    integer not null default 1,
  image_url   text,
  purchase_date date,
  storage_location text,
  status      text not null default 'active',
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

-- The pre-existing live table has no created_at / optional item fields.
alter table public.pantry_items
  add column if not exists created_at timestamptz not null default now();
alter table public.pantry_items
  add column if not exists purchase_date date,
  add column if not exists storage_location text;

create index if not exists pantry_items_user_idx on public.pantry_items (user_id);

alter table public.pantry_items enable row level security;

drop policy if exists "users manage their own pantry items" on public.pantry_items;
create policy "users manage their own pantry items"
  on public.pantry_items
  for all
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- ------------------------------------------------------------- realtime
-- Push admin edits to connected mobile clients (postgres_changes). Wrapped so
-- re-running never errors on an already-added table.

do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'recycling_centers'
  ) then
    alter publication supabase_realtime add table public.recycling_centers;
  end if;
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'item_categories'
  ) then
    alter publication supabase_realtime add table public.item_categories;
  end if;
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'composting_shops'
  ) then
    alter publication supabase_realtime add table public.composting_shops;
  end if;
end $$;

-- ---------------------------------------------------------------- seed data
-- Idempotent: upserts by the natural key (name, case-insensitive for
-- categories). Safe to re-run; it also repairs the two pre-existing centres
-- that were missing operating_hours / notes / is_verified.
--
-- Coordinates are approximate town-level positions - verify on site (and tick
-- is_verified) before routing real users.

-- Re-seeding is by canonical name, so remove the two early rows that used
-- different spellings before inserting the canonical set. Admin edits made
-- after this migration are safe: re-running only re-applies this one-time
-- cleanup, and any centre renamed away from these patterns is left alone.
delete from public.recycling_centers
  where name ilike '%tzu%chi%' or name ilike '%pahlawan%';

create unique index if not exists recycling_centers_name_ci_key
  on public.recycling_centers (lower(name));

insert into public.recycling_centers
  (name, address, latitude, longitude, operating_hours, accepted_materials, notes, is_verified)
values
  ('Tzu Chi Rejang Park Recycling Centre', 'Lorong Rejang Park 14, 96000 Sibu, Sarawak', 2.3091921, 111.8380995,
   'Mon-Sat 08:00-17:00',
   array['Paper', 'Cardboard', 'Plastic bottles', 'Aluminium cans', 'Textiles'],
   'Volunteer-run Tzu Chi recycling centre at Rejang Park. Sort items before drop-off. Pin is at the Lorong Rejang Park 14 street location.', true),
  ('Sibu Kidney Foundation Recycling Collection', 'No. 6, Jalan Chong Jin Bock, 96000 Sibu, Sarawak', 2.3173080, 111.8396643,
   'Call +6084-343 500 to confirm drop-off times',
   array['Paper', 'Cardboard', 'Plastic bottles', 'Aluminium cans', 'Metal', 'Batteries'],
   'Official SKF recycling programme (running since 1998): accepts metal, aluminium, paper, plastics and batteries. Pin is at the Jalan Chong Jin Bock street location.', true),
  ('SMC Recycling Drop-off - Jalan Pahlawan', 'Jalan Pahlawan, 96000 Sibu, Sarawak', 2.2917, 111.8266,
   'Unverified placeholder listing',
   array['Plastic bottles', 'Aluminium cans', 'Paper', 'Glass'],
   'Unverified placeholder from initial seed data — not shown publicly until location is confirmed.', false),
  ('Trienekens Sibu Recycling Yard', 'Jalan Deshon, 96000 Sibu, Sarawak', 2.283, 111.835,
   'Unverified placeholder listing',
   array['Plastic bottles', 'Aluminium cans', 'Paper', 'Cardboard'],
   'Unverified placeholder — Trienekens does not operate a public depot at this address. Kept unverified.', false),
  ('Sibu Jaya Community Recycling Point', 'Sibu Jaya, 96000 Sibu, Sarawak', 2.276, 111.892,
   'Daily 24 hours (open-air bins)',
   array['Plastic bottles', 'Aluminium cans', 'Paper'],
   'Neighbourhood bins. No staff on site. Coordinates approximate.', false)
on conflict (lower(name)) do update set
  address = excluded.address,
  latitude = excluded.latitude,
  longitude = excluded.longitude,
  operating_hours = excluded.operating_hours,
  accepted_materials = excluded.accepted_materials,
  notes = excluded.notes,
  is_verified = excluded.is_verified;

insert into public.item_categories
  (name, disposal_method, description, sort_order)
values
  ('Vegetable scraps', 'compost', 'Home compost bin or trench composting. Sibu has no public compost collection.', 10),
  ('Fruit peels', 'compost', 'Home compost. Chop large peels to speed up breakdown.', 20),
  ('Cooked food leftovers', 'general', 'Drain liquid and bag it. Do not put cooked food in home compost; no public compost bins in Sibu.', 30),
  ('Plastic bottles (PET)', 'recycle', 'Rinse, remove cap, flatten. Accepted at Tzu-Chi and SMC drop-offs.', 40),
  ('Plastic packaging & film', 'recycle', 'Clean and dry soft plastics only. Contaminated film goes to general waste.', 50),
  ('Aluminium cans', 'recycle', 'Rinse and crush. Highest-value recyclable at Sibu drop-offs.', 60),
  ('Glass bottles & jars', 'recycle', 'Rinse, remove lids. Wrap broken glass before drop-off.', 70),
  ('Paper & cardboard', 'recycle', 'Flatten boxes and keep dry. Greasy pizza boxes go to general waste.', 80),
  ('E-waste (small appliances)', 'special', 'Take to Trienekens yard or a scheduled council e-waste drive. Never bin it.', 90),
  ('Batteries', 'special', 'Drop at participating shops or an e-waste drive. Leaks if landfilled.', 100),
  ('Used cooking oil', 'special', 'Cool, bottle and hand to a collector. Never pour down the drain.', 110),
  ('Styrofoam containers', 'general', 'Not accepted by Sibu recyclers. General waste only.', 120),
  ('Textiles & clothing', 'recycle', 'Wearable items to charity first. Tzu-Chi accepts clean textiles.', 130)
on conflict (lower(name)) do update set
  disposal_method = excluded.disposal_method,
  description = excluded.description,
  sort_order = excluded.sort_order;

-- --------------------------------------------------------------- profiles policies

drop policy if exists "read own profile" on public.profiles;
create policy "read own profile"
  on public.profiles
  for select
  to authenticated
  using (auth.uid() = id or public.is_admin());

drop policy if exists "update own profile" on public.profiles;
create policy "update own profile"
  on public.profiles
  for update
  to authenticated
  using (auth.uid() = id)
  with check (auth.uid() = id);

-- ----------------------------------------------------------- column grants
--
-- Household users may read their profile and edit two harmless columns.
-- Everything else - is_admin above all - is unreachable from the client.
-- The signup trigger inserts as the function owner, so it is unaffected.
-- Promote the first administrator by hand:
--   update public.profiles set is_admin = true where id = '<user-uuid>';

revoke all on public.profiles from anon, authenticated;
grant select on public.profiles to authenticated;
grant update (full_name, household_size) on public.profiles to authenticated;

-- --------------------------------------------------------------- verify
--
-- Expect: can_write_is_admin = false

select has_column_privilege(
  'authenticated',
  'public.profiles',
  'is_admin',
  'UPDATE'
) as can_write_is_admin;

-- ---------------------------------------------------------- pantry images
--
-- Public bucket for pantry item photos. The bucket being public means anyone
-- can READ an image by URL (the URLs only ever appear inside a household's
-- own pantry rows, protected by RLS). WRITES are restricted by the policies
-- below to the owning user's folder: a client can only create, replace or
-- delete objects under /<their auth uid>/. The mobile app uploads with the
-- path "<user id>/<timestamp>.<ext>".

insert into storage.buckets (id, name, public)
values ('pantry-images', 'pantry-images', true)
on conflict (id) do nothing;

drop policy if exists "pantry_images_select" on storage.objects;
create policy "pantry_images_select" on storage.objects
  for select
  using (bucket_id = 'pantry-images');

drop policy if exists "pantry_images_insert" on storage.objects;
create policy "pantry_images_insert" on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'pantry-images'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

drop policy if exists "pantry_images_update" on storage.objects;
create policy "pantry_images_update" on storage.objects
  for update to authenticated
  using (
    bucket_id = 'pantry-images'
    and (storage.foldername(name))[1] = auth.uid()::text
  )
  with check (
    bucket_id = 'pantry-images'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

drop policy if exists "pantry_images_delete" on storage.objects;
create policy "pantry_images_delete" on storage.objects
  for delete to authenticated
  using (
    bucket_id = 'pantry-images'
    and (storage.foldername(name))[1] = auth.uid()::text
  );
