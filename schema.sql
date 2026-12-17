-- IRIS Seal Band website database (Supabase / PostgreSQL)
-- Public visitors can only INSERT. Only staff listed in public.staff can read or update.

create table if not exists public.staff (
  email text primary key,
  name text,
  role text default 'Admin',
  created_at timestamptz default now()
);

create or replace function public.is_staff() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.staff where lower(email) = lower(auth.jwt() ->> 'email'));
$$;

create table if not exists public.orders (
  id bigint generated always as identity primary key,
  ref text unique not null,
  created_at timestamptz default now(),
  plan text check (plan in ('sub','one')),
  size text, print text,
  qty integer check (qty between 1 and 10000000),
  entity text, reg_name text, tax_id text, branch text, invoice_email text, address text,
  delivery_date date, time_window text, payment text,
  subtotal numeric, vat numeric, total numeric,
  status text default 'new' check (status in ('new','paid','packing','shipped','delivered','cancelled')),
  lang text
);

create table if not exists public.sample_requests (
  id bigint generated always as identity primary key,
  ref text unique not null,
  created_at timestamptz default now(),
  business text not null, business_type text, containers text, orders_per_day text, food_type text,
  contact text not null, phone text not null, line_id text, email text, address text not null,
  consent_privacy boolean not null check (consent_privacy), consent_marketing boolean default false,
  status text default 'new' check (status in ('new','contacted','trial','won','lost'))
);

create table if not exists public.diner_reports (
  id bigint generated always as identity primary key,
  created_at timestamptz default now(),
  lot text, shop text, problem text, colour text,
  phone text, consent_phone boolean default false,
  owner text, status text default 'open' check (status in ('open','closed')),
  check (phone is null or phone = '' or consent_phone)
);

create table if not exists public.scans (
  id bigint generated always as identity primary key,
  created_at timestamptz default now(),
  lot text, shop text,
  colour text check (colour in ('blue','purple','green','torn'))
);

create table if not exists public.survey_answers (
  id bigint generated always as identity primary key,
  created_at timestamptz default now(),
  lot text, shop text,
  q1 smallint check (q1 between 1 and 5), q2 smallint check (q2 between 1 and 5), q3 smallint check (q3 between 1 and 5)
);

create table if not exists public.contact_messages (
  id bigint generated always as identity primary key,
  created_at timestamptz default now(),
  email text not null, message text not null,
  consent_privacy boolean not null check (consent_privacy),
  status text default 'open'
);

do $$
declare t text;
begin
  foreach t in array array['orders','sample_requests','diner_reports','scans','survey_answers','contact_messages'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('drop policy if exists "public insert" on public.%I', t);
    execute format('create policy "public insert" on public.%I for insert to anon, authenticated with check (true)', t);
    execute format('drop policy if exists "staff read" on public.%I', t);
    execute format('create policy "staff read" on public.%I for select to authenticated using (public.is_staff())', t);
    execute format('drop policy if exists "staff update" on public.%I', t);
    execute format('create policy "staff update" on public.%I for update to authenticated using (public.is_staff()) with check (public.is_staff())', t);
    execute format('grant insert on public.%I to anon, authenticated', t);
    execute format('grant select, update on public.%I to authenticated', t);
  end loop;
end $$;

alter table public.staff enable row level security;
drop policy if exists "staff read self" on public.staff;
create policy "staff read self" on public.staff for select to authenticated using (public.is_staff());
grant select on public.staff to authenticated;
