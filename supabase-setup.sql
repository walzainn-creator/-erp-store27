-- =====================================================================
--  نظام ERP المتكامل — إعداد قاعدة البيانات السحابية (Supabase)
--  تصميم Wail Elzain
--
--  الخطوة الوحيدة المطلوبة منك قبل التشغيل:
--  غيّر الإيميل في السطر الأخير من هذا الملف إلى إيميلك (حساب المالك).
--  ثم انسخ الملف كاملاً والصقه في: Supabase ← SQL Editor ← New query ← Run
--  (يمكن تشغيله أكثر من مرة بأمان)
-- =====================================================================

-- 1) المستخدمون والصلاحيات
create table if not exists public.erp_members (
  email      text primary key,
  role       text not null default 'staff' check (role in ('owner','staff')),
  name       text,
  active     boolean not null default true,
  created_at timestamptz not null default now()
);

-- 2) كل بيانات النظام (أصناف، فواتير، عملاء، مهام ...)
create table if not exists public.erp_records (
  store      text not null,
  id         text not null,
  data       jsonb not null default '{}'::jsonb,
  deleted    boolean not null default false,
  updated_at timestamptz not null default now(),
  updated_by text,
  primary key (store, id)
);
create index if not exists erp_records_updated_idx on public.erp_records (updated_at);

-- 3) كتالوج المتجر العام (ما يراه الزبائن فقط: الاسم والسعر والتوفر والصورة)
create table if not exists public.erp_catalog (
  id         text primary key,
  name       text,
  code       text,
  price      numeric,
  unit       text,
  category   text,
  available  boolean default true,
  img        text,
  updated_at timestamptz not null default now()
);

-- 4) بيانات المتجر العامة (الاسم، العملة، رقم واتساب ...)
create table if not exists public.erp_public (
  id   text primary key,
  data jsonb not null default '{}'::jsonb
);

-- 5) عدّادات أرقام الفواتير (تمنع تكرار الرقم بين الأجهزة)
create table if not exists public.erp_counters (
  prefix text primary key,
  n      bigint not null default 0
);

-- وقت التحديث يُضبط من الخادم دائماً
create or replace function public.erp_touch() returns trigger language plpgsql as $$
begin new.updated_at := now(); return new; end $$;
drop trigger if exists erp_records_touch on public.erp_records;
create trigger erp_records_touch before insert or update on public.erp_records for each row execute function public.erp_touch();
drop trigger if exists erp_catalog_touch on public.erp_catalog;
create trigger erp_catalog_touch before insert or update on public.erp_catalog for each row execute function public.erp_touch();

-- صلاحية المستخدم الحالي (owner / staff / null)
create or replace function public.erp_role() returns text
language sql stable security definer set search_path = public as $$
  select role from public.erp_members
  where lower(email) = lower(coalesce(auth.jwt() ->> 'email', '')) and active
  limit 1
$$;
grant execute on function public.erp_role() to anon, authenticated;

-- رقم تسلسلي ذري
create or replace function public.erp_next_no(p text, p_min bigint default 1) returns bigint
language plpgsql security definer set search_path = public as $$
declare v bigint;
begin
  if public.erp_role() is null then raise exception 'not allowed'; end if;
  insert into public.erp_counters as c (prefix, n) values (p, greatest(coalesce(p_min, 1), 1))
  on conflict (prefix) do update set n = greatest(c.n + 1, excluded.n)
  returning n into v;
  return v;
end $$;
grant execute on function public.erp_next_no(text, bigint) to authenticated;

-- ===== الحماية (Row Level Security) =====
alter table public.erp_members  enable row level security;
alter table public.erp_records  enable row level security;
alter table public.erp_catalog  enable row level security;
alter table public.erp_public   enable row level security;
alter table public.erp_counters enable row level security;

drop policy if exists members_read  on public.erp_members;
drop policy if exists members_owner on public.erp_members;
create policy members_read  on public.erp_members for select to authenticated using (public.erp_role() is not null);
create policy members_owner on public.erp_members for all    to authenticated using (public.erp_role() = 'owner') with check (public.erp_role() = 'owner');

drop policy if exists records_rw on public.erp_records;
create policy records_rw on public.erp_records for all to authenticated
  using (public.erp_role() is not null) with check (public.erp_role() is not null);

drop policy if exists catalog_read  on public.erp_catalog;
drop policy if exists catalog_write on public.erp_catalog;
create policy catalog_read  on public.erp_catalog for select to anon, authenticated using (true);
create policy catalog_write on public.erp_catalog for all to authenticated using (public.erp_role() is not null) with check (public.erp_role() is not null);

drop policy if exists public_read  on public.erp_public;
drop policy if exists public_write on public.erp_public;
create policy public_read  on public.erp_public for select to anon, authenticated using (true);
create policy public_write on public.erp_public for all to authenticated using (public.erp_role() = 'owner') with check (public.erp_role() = 'owner');

-- التحديث الفوري بين الأجهزة
do $$ begin
  alter publication supabase_realtime add table public.erp_records;
exception when duplicate_object then null; when undefined_object then null; end $$;

-- ===== حساب المالك: ضع إيميلك هنا =====
insert into public.erp_members (email, role, name)
values (lower('YOUR_EMAIL@example.com'), 'owner', 'المالك')
on conflict (email) do update set role = 'owner', active = true;
