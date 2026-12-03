-- Portal Transparansi Klaim: security and workflow hardening
-- Applied to the linked project during development; retain this migration for reproducibility.

create schema if not exists private;
revoke all on schema private from public, anon;
grant usage on schema private to authenticated;

do $move$ begin if to_regprocedure('public.jwt_app_role()') is not null then alter function public.jwt_app_role() set schema private; end if; end $move$;
revoke all on function private.jwt_app_role() from public, anon;
grant execute on function private.jwt_app_role() to authenticated;

do $move$ begin if to_regprocedure('public.current_employee_id()') is not null then alter function public.current_employee_id() set schema private; end if; end $move$;
revoke all on function private.current_employee_id() from public, anon;
grant execute on function private.current_employee_id() to authenticated;

revoke all on function public.handle_new_auth_user() from public, anon, authenticated;
revoke all on function public.prevent_profile_role_escalation() from public, anon, authenticated;

revoke update on table public.contributions, public.shift_registrations, public.service_episodes from authenticated;


alter table public.contributions add column if not exists verification_note text;
alter table public.shift_registrations add column if not exists verification_note text;
alter table public.service_episodes add column if not exists verification_note text;
revoke update (verified_by, verified_at, notes) on table public.contributions from authenticated;
revoke update (verified_by, verified_at, notes) on table public.shift_registrations from authenticated;
revoke update (verified_by, verified_at) on table public.service_episodes from authenticated;
grant update (status, verification_note) on table public.contributions to authenticated;
grant update (status, verification_note) on table public.shift_registrations to authenticated;
grant update (status, verification_note) on table public.service_episodes to authenticated;

create unique index if not exists profiles_employee_id_unique
  on public.profiles(employee_id) where employee_id is not null;

alter table public.remuneration_periods
  drop constraint if exists remuneration_periods_status_check;
alter table public.remuneration_periods
  add constraint remuneration_periods_status_check
  check (status = any (array['draft','open','verification','locked','archived']::text[]));

revoke all privileges on table public.calculation_runs, public.remuneration_items,
  public.noncapitation_transactions, public.approval_logs from authenticated, anon;

-- Split ALL policies to avoid duplicate permissive SELECT policies.
do $block$
declare r record; v_roles text;
begin
  for r in
    select tablename, policyname, roles, qual, with_check
    from pg_policies
    where schemaname='public' and cmd='ALL'
  loop
    v_roles := array_to_string(r.roles, ', ');
    execute format('drop policy %I on public.%I', r.policyname, r.tablename);
    execute format('create policy %I on public.%I for insert to %s with check (%s)',
      r.policyname||'_insert', r.tablename, v_roles, coalesce(r.with_check,r.qual));
    execute format('create policy %I on public.%I for update to %s using (%s) with check (%s)',
      r.policyname||'_update', r.tablename, v_roles, r.qual, coalesce(r.with_check,r.qual));
    execute format('create policy %I on public.%I for delete to %s using (%s)',
      r.policyname||'_delete', r.tablename, v_roles, r.qual);
  end loop;
end;
$block$;

create or replace function private.stamp_claim_verification()
returns trigger language plpgsql security invoker set search_path = ''
as $fn$
begin
  if new.status is distinct from old.status then
    new.verified_by := (select auth.uid());
    new.verified_at := now();
  end if;
  return new;
end;
$fn$;
revoke all on function private.stamp_claim_verification() from public, anon;
grant execute on function private.stamp_claim_verification() to authenticated;

create or replace function private.prepare_contribution_submission()
returns trigger language plpgsql security invoker set search_path = ''
as $fn$
declare v_points numeric; v_period_status text;
begin
  select status into v_period_status from public.remuneration_periods where id = new.period_id;
  if v_period_status is distinct from 'open' then
    raise exception 'Periode klaim belum dibuka atau sudah ditutup';
  end if;
  select points into v_points from public.activity_catalog
    where id = new.activity_id and is_active = true;
  if v_points is null then raise exception 'Aktivitas tidak aktif atau tidak ditemukan'; end if;
  if new.quantity is null or new.quantity <= 0 then raise exception 'Kuantitas klaim harus lebih dari nol'; end if;
  new.points_snapshot := v_points * new.quantity;
  new.submitted_by := (select auth.uid());
  new.status := 'submitted';
  return new;
end;
$fn$;
revoke all on function private.prepare_contribution_submission() from public, anon;
grant execute on function private.prepare_contribution_submission() to authenticated;

create or replace function private.prepare_shift_submission()
returns trigger language plpgsql security invoker set search_path = ''
as $fn$
declare v_period_status text; v_shift_active boolean;
begin
  select status into v_period_status from public.remuneration_periods where id = new.period_id;
  if v_period_status is distinct from 'open' then
    raise exception 'Periode klaim belum dibuka atau sudah ditutup';
  end if;
  select is_active into v_shift_active from public.shift_types where id = new.shift_type_id;
  if v_shift_active is distinct from true then raise exception 'Jenis shift tidak aktif atau tidak ditemukan'; end if;
  new.submitted_by := (select auth.uid());
  new.status := 'submitted';
  return new;
end;
$fn$;
revoke all on function private.prepare_shift_submission() from public, anon;
grant execute on function private.prepare_shift_submission() to authenticated;

create or replace function private.prepare_episode_submission()
returns trigger language plpgsql security invoker set search_path = ''
as $fn$
declare v_period_status text;
begin
  select status into v_period_status from public.remuneration_periods where id = new.period_id;
  if v_period_status is distinct from 'open' then
    raise exception 'Periode klaim belum dibuka atau sudah ditutup';
  end if;
  if new.quantity is null or new.quantity <= 0 then raise exception 'Jumlah pelayanan harus lebih dari nol'; end if;
  new.status := 'submitted';
  return new;
end;
$fn$;
revoke all on function private.prepare_episode_submission() from public, anon;
grant execute on function private.prepare_episode_submission() to authenticated;

create or replace function private.audit_claim_change()
returns trigger language plpgsql security definer set search_path = ''
as $fn$
declare v_record_id text;
begin
  v_record_id := coalesce(to_jsonb(new)->>'id',to_jsonb(new)->>'user_id',to_jsonb(new)->>'key',
                          to_jsonb(old)->>'id',to_jsonb(old)->>'user_id',to_jsonb(old)->>'key');
  insert into public.audit_logs(actor_id, table_name, record_id, action, old_data, new_data)
  values ((select auth.uid()), tg_table_name, v_record_id, tg_op,
          case when tg_op='INSERT' then null else to_jsonb(old) end,
          case when tg_op='DELETE' then null else to_jsonb(new) end);
  if tg_op='DELETE' then return old; end if;
  return new;
end;
$fn$;
revoke all on function private.audit_claim_change() from public, anon, authenticated;

drop trigger if exists contributions_prepare_submission on public.contributions;
create trigger contributions_prepare_submission before insert on public.contributions
  for each row execute function private.prepare_contribution_submission();
drop trigger if exists shifts_prepare_submission on public.shift_registrations;
create trigger shifts_prepare_submission before insert on public.shift_registrations
  for each row execute function private.prepare_shift_submission();
drop trigger if exists episodes_prepare_submission on public.service_episodes;
create trigger episodes_prepare_submission before insert on public.service_episodes
  for each row execute function private.prepare_episode_submission();

drop trigger if exists contributions_stamp_verification on public.contributions;
create trigger contributions_stamp_verification before update on public.contributions
  for each row execute function private.stamp_claim_verification();
drop trigger if exists shifts_stamp_verification on public.shift_registrations;
create trigger shifts_stamp_verification before update on public.shift_registrations
  for each row execute function private.stamp_claim_verification();
drop trigger if exists episodes_stamp_verification on public.service_episodes;
create trigger episodes_stamp_verification before update on public.service_episodes
  for each row execute function private.stamp_claim_verification();

drop trigger if exists contributions_audit on public.contributions;
create trigger contributions_audit after insert or update or delete on public.contributions
  for each row execute function private.audit_claim_change();
drop trigger if exists shifts_audit on public.shift_registrations;
create trigger shifts_audit after insert or update or delete on public.shift_registrations
  for each row execute function private.audit_claim_change();
drop trigger if exists episodes_audit on public.service_episodes;
create trigger episodes_audit after insert or update or delete on public.service_episodes
  for each row execute function private.audit_claim_change();
drop trigger if exists employees_audit on public.employees;
create trigger employees_audit after insert or update or delete on public.employees
  for each row execute function private.audit_claim_change();
drop trigger if exists profiles_audit on public.profiles;
create trigger profiles_audit after insert or update or delete on public.profiles
  for each row execute function private.audit_claim_change();
drop trigger if exists periods_audit on public.remuneration_periods;
create trigger periods_audit after insert or update or delete on public.remuneration_periods
  for each row execute function private.audit_claim_change();
drop trigger if exists activity_catalog_audit on public.activity_catalog;
create trigger activity_catalog_audit after insert or update or delete on public.activity_catalog
  for each row execute function private.audit_claim_change();
drop trigger if exists shift_types_audit on public.shift_types;
create trigger shift_types_audit after insert or update or delete on public.shift_types
  for each row execute function private.audit_claim_change();
