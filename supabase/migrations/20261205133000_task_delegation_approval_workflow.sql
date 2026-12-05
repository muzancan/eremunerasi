-- Direct employee-to-employee task handover with recipient approval only.
create table if not exists public.task_delegations (
  id uuid primary key default gen_random_uuid(),
  period_id uuid not null references public.remuneration_periods(id) on delete restrict,
  from_employee_id uuid not null references public.employees(id) on delete restrict,
  to_employee_id uuid not null references public.employees(id) on delete restrict,
  requested_by_user_id uuid not null references auth.users(id) on delete restrict,
  recipient_user_id uuid not null references auth.users(id) on delete restrict,
  task_title text not null,
  reason text not null,
  status text not null default 'pending' check (status in ('pending','accepted','rejected','cancelled')),
  response_note text,
  accepted_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint task_delegations_distinct_employees check (from_employee_id <> to_employee_id)
);
create index if not exists task_delegations_recipient_status_idx on public.task_delegations(recipient_user_id,status,created_at desc);
create index if not exists task_delegations_sender_idx on public.task_delegations(requested_by_user_id,created_at desc);
alter table public.task_delegations enable row level security;
revoke all on public.task_delegations from anon, authenticated;
grant select, insert on public.task_delegations to authenticated;
grant update (status,response_note,accepted_at,updated_at) on public.task_delegations to authenticated;
drop policy if exists task_delegations_read_participants on public.task_delegations;
create policy task_delegations_read_participants on public.task_delegations for select to authenticated using (requested_by_user_id=(select auth.uid()) or recipient_user_id=(select auth.uid()));
drop policy if exists task_delegations_create_own on public.task_delegations;
create policy task_delegations_create_own on public.task_delegations for insert to authenticated with check (
 requested_by_user_id=(select auth.uid())
 and exists(select 1 from public.profiles p where p.user_id=(select auth.uid()) and p.employee_id=from_employee_id and p.is_active=true)
 and exists(select 1 from public.profiles p where p.user_id=recipient_user_id and p.employee_id=to_employee_id and p.is_active=true)
 and status='pending' and accepted_at is null
);
drop policy if exists task_delegations_recipient_respond on public.task_delegations;
create policy task_delegations_recipient_respond on public.task_delegations for update to authenticated using (recipient_user_id=(select auth.uid()) and status='pending') with check (recipient_user_id=(select auth.uid()) and status in ('accepted','rejected'));
create or replace function private.prepare_task_delegation()
returns trigger language plpgsql security invoker set search_path=''
as $fn$
declare v_period_status text;
begin
 if tg_op='INSERT' then
   select status into v_period_status from public.remuneration_periods where id=new.period_id;
   if v_period_status is distinct from 'open' then raise exception 'Periode klaim belum dibuka.'; end if;
   if new.requested_by_user_id is distinct from (select auth.uid()) then raise exception 'Pengaju tidak valid.'; end if;
   if not exists(select 1 from public.profiles p where p.user_id=new.recipient_user_id and p.employee_id=new.to_employee_id and p.is_active=true) then raise exception 'Akun petugas pengganti belum aktif atau belum tertaut.'; end if;
 else
   if old.status <> 'pending' or new.status not in ('accepted','rejected') then raise exception 'Permintaan ini tidak dapat diubah.'; end if;
   if new.period_id is distinct from old.period_id or new.from_employee_id is distinct from old.from_employee_id or new.to_employee_id is distinct from old.to_employee_id or new.requested_by_user_id is distinct from old.requested_by_user_id or new.recipient_user_id is distinct from old.recipient_user_id or new.task_title is distinct from old.task_title or new.reason is distinct from old.reason then raise exception 'Rincian pengajuan tidak boleh diubah saat merespons.'; end if;
   new.accepted_at := case when new.status='accepted' then now() else null end;
   new.updated_at := now();
 end if;
 return new;
end;
$fn$;
revoke all on function private.prepare_task_delegation() from public,anon;
drop trigger if exists task_delegations_prepare on public.task_delegations;
create trigger task_delegations_prepare before insert or update on public.task_delegations for each row execute function private.prepare_task_delegation();
create or replace function private.notify_task_delegation()
returns trigger language plpgsql security definer set search_path=''
as $fn$
declare v_sender_name text; v_recipient_name text;
begin
 select full_name into v_sender_name from public.employees where id=new.from_employee_id;
 select full_name into v_recipient_name from public.employees where id=new.to_employee_id;
 if tg_op='INSERT' then
   insert into public.notifications(recipient_user_id,title,message,entity_table,entity_id,event_type)
   values(new.recipient_user_id,'Permintaan serah terima tugas',coalesce(v_sender_name,'Rekan kerja')||' mengajukan pelimpahan tugas: '||new.task_title||'. Alasan: '||new.reason,'task_delegations',new.id::text,'delegation_requested');
 elsif new.status is distinct from old.status then
   insert into public.notifications(recipient_user_id,title,message,entity_table,entity_id,event_type)
   values(new.requested_by_user_id,'Respons serah terima tugas',coalesce(v_recipient_name,'Petugas pengganti')||case when new.status='accepted' then ' menerima' else ' menolak' end||' permintaan tugas: '||new.task_title||'.','task_delegations',new.id::text,'delegation_'||new.status);
 end if;
 return new;
end;
$fn$;
revoke all on function private.notify_task_delegation() from public,anon,authenticated;
drop trigger if exists task_delegations_notify on public.task_delegations;
create trigger task_delegations_notify after insert or update on public.task_delegations for each row execute function private.notify_task_delegation();
create or replace function public.list_delegation_recipients()
returns table(employee_id uuid,full_name text,profession text,recipient_user_id uuid)
language sql stable security definer set search_path=''
as $fn$
 select e.id,e.full_name,e.profession,p.user_id from public.employees e join public.profiles p on p.employee_id=e.id
 where e.is_active=true and p.is_active=true and p.user_id is distinct from (select auth.uid()) order by e.full_name;
$fn$;
revoke all on function public.list_delegation_recipients() from public,anon;
grant execute on function public.list_delegation_recipients() to authenticated;
alter table public.contributions add column if not exists task_delegation_id uuid null references public.task_delegations(id) on delete restrict;
create unique index if not exists contributions_task_delegation_unique on public.contributions(task_delegation_id) where task_delegation_id is not null;
create or replace function private.prepare_contribution_submission()
returns trigger language plpgsql security invoker set search_path=''
as $fn$
declare v_points numeric; v_period_status text; v_delegation record;
begin
 select status into v_period_status from public.remuneration_periods where id=new.period_id;
 if v_period_status is distinct from 'open' then raise exception 'Periode klaim belum dibuka atau sudah ditutup'; end if;
 select points into v_points from public.activity_catalog where id=new.activity_id and is_active=true;
 if v_points is null then raise exception 'Aktivitas tidak aktif atau tidak ditemukan'; end if;
 if new.quantity is null or new.quantity<=0 then raise exception 'Kuantitas klaim harus lebih dari nol'; end if;
 if new.task_delegation_id is not null then
   select * into v_delegation from public.task_delegations where id=new.task_delegation_id and status='accepted' and to_employee_id=new.employee_id and period_id=new.period_id;
   if not found then raise exception 'Pelimpahan belum disetujui, tidak sesuai periode, atau bukan ditujukan kepada akun Anda.'; end if;
   new.delegated_from_employee_id:=v_delegation.from_employee_id; new.delegation_reason:=v_delegation.reason;
 end if;
 new.points_snapshot:=v_points*new.quantity; new.submitted_by:=(select auth.uid()); new.status:='submitted'; return new;
end;
$fn$;
revoke all on function private.prepare_contribution_submission() from public,anon;
grant execute on function private.prepare_contribution_submission() to authenticated;

-- Profile visibility is restricted; validate the target account through a private definer helper.
create or replace function private.is_valid_delegation_recipient(p_employee_id uuid,p_user_id uuid)
returns boolean language sql stable security definer set search_path=''
as $fn$
 select exists(select 1 from public.profiles p join public.employees e on e.id=p.employee_id
 where p.user_id=p_user_id and p.employee_id=p_employee_id and p.is_active=true and e.is_active=true);
$fn$;
revoke all on function private.is_valid_delegation_recipient(uuid,uuid) from public,anon,authenticated;
drop policy if exists task_delegations_create_own on public.task_delegations;
create policy task_delegations_create_own on public.task_delegations for insert to authenticated with check (
 requested_by_user_id=(select auth.uid())
 and private.is_valid_delegation_recipient(from_employee_id,(select auth.uid()))
 and private.is_valid_delegation_recipient(to_employee_id,recipient_user_id)
 and status='pending' and accepted_at is null
);
create or replace function private.prepare_task_delegation()
returns trigger language plpgsql security invoker set search_path=''
as $fn$
declare v_period_status text;
begin
 if tg_op='INSERT' then
   select status into v_period_status from public.remuneration_periods where id=new.period_id;
   if v_period_status is distinct from 'open' then raise exception 'Periode klaim belum dibuka.'; end if;
   if new.requested_by_user_id is distinct from (select auth.uid()) then raise exception 'Pengaju tidak valid.'; end if;
   if not private.is_valid_delegation_recipient(new.to_employee_id,new.recipient_user_id) then raise exception 'Akun petugas pengganti belum aktif atau belum tertaut.'; end if;
 else
   if old.status <> 'pending' or new.status not in ('accepted','rejected') then raise exception 'Permintaan ini tidak dapat diubah.'; end if;
   if new.period_id is distinct from old.period_id or new.from_employee_id is distinct from old.from_employee_id or new.to_employee_id is distinct from old.to_employee_id or new.requested_by_user_id is distinct from old.requested_by_user_id or new.recipient_user_id is distinct from old.recipient_user_id or new.task_title is distinct from old.task_title or new.reason is distinct from old.reason then raise exception 'Rincian pengajuan tidak boleh diubah saat merespons.'; end if;
   new.accepted_at := case when new.status='accepted' then now() else null end;
   new.updated_at := now();
 end if;
 return new;
end;
$fn$;
