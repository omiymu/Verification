-- Run in the Supabase SQL Editor as the project owner.
create extension if not exists pgcrypto;

create table if not exists public.admin_users (
  user_id uuid primary key references auth.users(id) on delete cascade,
  created_at timestamptz not null default now()
);

create table if not exists public.taxpayers (
  id uuid primary key default gen_random_uuid(),
  business_name text not null check (length(btrim(business_name)) between 1 and 200),
  tin text,
  email text,
  phone text,
  address text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.receipts (
  id uuid primary key default gen_random_uuid(),
  verification_code text not null unique check (length(btrim(verification_code)) between 1 and 100),
  receipt_number text not null,
  taxpayer_id uuid not null references public.taxpayers(id) on delete restrict,
  issued_at timestamptz,
  serial_number text,
  z_number text,
  description text,
  subtotal numeric(14,2) not null default 0 check (subtotal >= 0),
  tax_amount numeric(14,2) not null default 0 check (tax_amount >= 0),
  total_amount numeric(14,2) not null check (total_amount >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (taxpayer_id, receipt_number)
);
create index if not exists receipts_taxpayer_id_idx on public.receipts(taxpayer_id);
create index if not exists receipts_created_at_idx on public.receipts(created_at desc);

create or replace function public.is_trvp_admin()
returns boolean language sql stable security definer
set search_path = '' as $$
  select exists (select 1 from public.admin_users a where a.user_id = (select auth.uid()))
$$;
revoke all on function public.is_trvp_admin() from public;
grant execute on function public.is_trvp_admin() to authenticated;

alter table public.admin_users enable row level security;
alter table public.taxpayers enable row level security;
alter table public.receipts enable row level security;

drop policy if exists "admins read own admin marker" on public.admin_users;
create policy "admins read own admin marker" on public.admin_users for select to authenticated using (user_id = (select auth.uid()));
drop policy if exists "admins manage taxpayers" on public.taxpayers;
create policy "admins manage taxpayers" on public.taxpayers for all to authenticated using (public.is_trvp_admin()) with check (public.is_trvp_admin());
drop policy if exists "admins manage receipts" on public.receipts;
create policy "admins manage receipts" on public.receipts for all to authenticated using (public.is_trvp_admin()) with check (public.is_trvp_admin());

-- Public lookup reveals only receipt fields intended for display, and only for a full exact code.
create or replace function public.public_receipt_lookup(lookup_code text)
returns table (
  verification_code text, receipt_number text, business_name text, tin text,
  serial_number text, z_number text, issued_at timestamptz, description text,
  subtotal numeric, tax_amount numeric, total_amount numeric
)
language sql stable security definer
set search_path = ''
as $$
  select r.verification_code, r.receipt_number, t.business_name, t.tin,
         r.serial_number, r.z_number, r.issued_at, r.description,
         r.subtotal, r.tax_amount, r.total_amount
  from public.receipts r
  join public.taxpayers t on t.id = r.taxpayer_id
  where r.verification_code = btrim(lookup_code)
  limit 1
$$;
revoke all on function public.public_receipt_lookup(text) from public;
grant execute on function public.public_receipt_lookup(text) to anon, authenticated;

-- Trigger timestamps for admin edits.
create or replace function public.trvp_touch_updated_at()
returns trigger language plpgsql set search_path = '' as $$
begin new.updated_at = now(); return new; end $$;
drop trigger if exists taxpayers_touch_updated_at on public.taxpayers;
create trigger taxpayers_touch_updated_at before update on public.taxpayers for each row execute function public.trvp_touch_updated_at();
drop trigger if exists receipts_touch_updated_at on public.receipts;
create trigger receipts_touch_updated_at before update on public.receipts for each row execute function public.trvp_touch_updated_at();

-- After creating an Auth user, add only that user's UUID to admin_users:
-- insert into public.admin_users(user_id) values ('AUTH_USER_UUID_HERE');
