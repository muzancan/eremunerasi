create table if not exists public.bpjs_receipts (
  id uuid primary key default gen_random_uuid(),
  period_id uuid not null unique references public.remuneration_periods(id) on delete restrict,
  amount numeric(16,2) not null check (amount >= 0),
  evidence_path text not null,
  notes text,
  recorded_by uuid not null default auth.uid(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table public.bpjs_receipts enable row level security;
revoke all on public.bpjs_receipts from anon, authenticated;
grant select, insert, update on public.bpjs_receipts to authenticated;
create policy bpjs_receipts_read_finance on public.bpjs_receipts
for select to authenticated
using ((select private.jwt_app_role()) = any (array['super_admin','admin']::text[]));
create policy bpjs_receipts_superadmin_insert on public.bpjs_receipts
for insert to authenticated
with check ((select private.jwt_app_role()) = 'super_admin' and recorded_by = (select auth.uid()));
create policy bpjs_receipts_superadmin_update on public.bpjs_receipts
for update to authenticated
using ((select private.jwt_app_role()) = 'super_admin')
with check ((select private.jwt_app_role()) = 'super_admin');
