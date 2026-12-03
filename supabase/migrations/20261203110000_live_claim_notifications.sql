-- Live Claim Tracking and persistent Notification Center
create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  recipient_user_id uuid not null references auth.users(id) on delete cascade,
  title text not null,
  message text not null,
  entity_table text not null,
  entity_id text,
  event_type text not null,
  is_read boolean not null default false,
  created_at timestamptz not null default now()
);

create index if not exists notifications_recipient_created_idx
  on public.notifications(recipient_user_id, created_at desc);
create index if not exists notifications_unread_idx
  on public.notifications(recipient_user_id, is_read, created_at desc);

alter table public.notifications enable row level security;
revoke all on public.notifications from anon, authenticated;
grant select on public.notifications to authenticated;
grant update (is_read) on public.notifications to authenticated;

drop policy if exists notifications_read_own on public.notifications;
create policy notifications_read_own on public.notifications
for select to authenticated
using (recipient_user_id = (select auth.uid()));

drop policy if exists notifications_update_own on public.notifications;
create policy notifications_update_own on public.notifications
for update to authenticated
using (recipient_user_id = (select auth.uid()))
with check (recipient_user_id = (select auth.uid()));

create or replace function private.create_claim_notification()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_new jsonb := to_jsonb(new);
  v_old jsonb;
  v_status text;
  v_employee_id uuid;
  v_actor_id uuid := (select auth.uid());
  v_title text;
  v_message text;
  v_event_type text;
  v_period_label text;
begin
  if tg_op = 'UPDATE' then
    v_old := to_jsonb(old);
    if v_old->>'status' is not distinct from v_new->>'status' then
      return new;
    end if;
  end if;

  v_status := coalesce(v_new->>'status', 'updated');
  v_employee_id := nullif(v_new->>'employee_id', '')::uuid;

  if tg_table_name = 'remuneration_periods' then
    if tg_op = 'INSERT' then return new; end if;
    v_period_label := lpad(coalesce(v_new->>'period_month', ''), 2, '0') || '/' || coalesce(v_new->>'period_year', '');
    v_title := 'Periode klaim diperbarui';
    v_message := case v_status
      when 'open' then 'Periode ' || v_period_label || ' telah dibuka.'
      when 'verification' then 'Pengajuan periode ' || v_period_label || ' telah ditutup untuk verifikasi.'
      when 'locked' then 'Periode ' || v_period_label || ' telah dikunci.'
      when 'archived' then 'Periode ' || v_period_label || ' telah diarsipkan.'
      else 'Status periode ' || v_period_label || ' berubah menjadi ' || v_status || '.'
    end;
    v_event_type := 'period_' || v_status;

    insert into public.notifications(recipient_user_id, title, message, entity_table, entity_id, event_type)
    select p.user_id, v_title, v_message, tg_table_name, v_new->>'id', v_event_type
    from public.profiles p
    where p.is_active = true
      and p.user_id is distinct from v_actor_id;
  else
    v_title := case tg_table_name
      when 'contributions' then 'Klaim aktivitas'
      when 'shift_registrations' then 'Pencatatan jadwal jaga'
      else 'Episode pelayanan'
    end;
    if tg_op = 'INSERT' then
      v_message := 'Pengajuan baru masuk dan menunggu verifikasi.';
      v_event_type := 'claim_submitted';
    else
      v_message := case v_status
        when 'verified' then 'Pengajuan telah diverifikasi.'
        when 'rejected' then 'Pengajuan ditolak. Periksa catatan verifikator.'
        when 'submitted' then 'Pengajuan kembali menunggu verifikasi.'
        else 'Status pengajuan berubah menjadi ' || v_status || '.'
      end;
      v_event_type := 'claim_' || v_status;
    end if;

    insert into public.notifications(recipient_user_id, title, message, entity_table, entity_id, event_type)
    select p.user_id, v_title, v_message, tg_table_name, v_new->>'id', v_event_type
    from public.profiles p
    where p.is_active = true
      and p.user_id is distinct from v_actor_id
      and (
        p.app_role = any(array['super_admin','admin','verifier','treasurer','leadership']::text[])
        or (v_employee_id is not null and p.employee_id = v_employee_id)
      );
  end if;

  return new;
end;
$function$;

revoke all on function private.create_claim_notification() from public, anon, authenticated;

drop trigger if exists contributions_notify_claim on public.contributions;
create trigger contributions_notify_claim
after insert or update on public.contributions
for each row execute function private.create_claim_notification();

drop trigger if exists shifts_notify_claim on public.shift_registrations;
create trigger shifts_notify_claim
after insert or update on public.shift_registrations
for each row execute function private.create_claim_notification();

drop trigger if exists episodes_notify_claim on public.service_episodes;
create trigger episodes_notify_claim
after insert or update on public.service_episodes
for each row execute function private.create_claim_notification();

drop trigger if exists periods_notify_claim on public.remuneration_periods;
create trigger periods_notify_claim
after insert or update on public.remuneration_periods
for each row execute function private.create_claim_notification();

do $publication$
begin
  if not exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    raise exception 'Supabase Realtime publication does not exist';
  end if;
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'notifications'
  ) then
    alter publication supabase_realtime add table public.notifications;
  end if;
end;
$publication$;
