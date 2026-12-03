-- Security hardening for inpatient episode PHI.
-- The browser uses only the narrow RPC below; it never queries the episode table.
-- Existing episode rows are preserved.

drop policy if exists inpatient_episode_read on public.inpatient_episodes;
create policy inpatient_episode_read
  on public.inpatient_episodes
  for select
  to authenticated
  using (
    created_by = (select auth.uid())
    or (select private.jwt_app_role()) = any (
      array['super_admin', 'admin', 'verifier', 'leadership']::text[]
    )
  );

drop policy if exists inpatient_episode_insert on public.inpatient_episodes;
create policy inpatient_episode_insert
  on public.inpatient_episodes
  for insert
  to authenticated
  with check (
    created_by = (select auth.uid())
    and (select private.jwt_app_role()) = any (
      array['super_admin', 'admin', 'employee']::text[]
    )
  );

-- Remove direct Data API table access (including anon). The RPC runs as its
-- owner and returns only an opaque id and episode code to an authenticated user.
revoke all privileges on table public.inpatient_episodes from public, anon, authenticated;

create or replace function public.get_or_create_inpatient_episode(
  p_period_id uuid,
  p_patient_mrn text,
  p_admission_date date
)
returns table(id uuid, episode_code text)
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_role text;
  v_period_status text;
  v_episode public.inpatient_episodes%rowtype;
begin
  if (select auth.uid()) is null then
    raise exception 'Autentikasi diperlukan';
  end if;

  select p.app_role into v_role
  from public.profiles p
  where p.user_id = (select auth.uid()) and p.is_active = true;

  if v_role is null or v_role not in ('super_admin', 'admin', 'employee') then
    raise exception 'Akun tidak memiliki izin membuat episode rawat inap';
  end if;

  if nullif(pg_catalog.btrim(p_patient_mrn), '') is null or p_admission_date is null then
    raise exception 'Nomor rekam medis dan tanggal masuk wajib diisi';
  end if;

  select rp.status into v_period_status
  from public.remuneration_periods rp
  where rp.id = p_period_id;

  if v_period_status is distinct from 'open' then
    raise exception 'Periode klaim belum dibuka atau sudah ditutup';
  end if;

  select ie.* into v_episode
  from public.inpatient_episodes ie
  where ie.patient_mrn = pg_catalog.btrim(p_patient_mrn)
    and ie.admission_date = p_admission_date;

  if found then
    if v_episode.period_id is distinct from p_period_id then
      raise exception 'Episode rawat inap tersebut sudah tercatat pada periode lain';
    end if;
    return query select v_episode.id, v_episode.episode_code;
    return;
  end if;

  insert into public.inpatient_episodes(period_id, patient_mrn, admission_date, created_by)
  values (p_period_id, pg_catalog.btrim(p_patient_mrn), p_admission_date, (select auth.uid()))
  on conflict (patient_mrn, admission_date) do nothing
  returning * into v_episode;

  if not found then
    select ie.* into v_episode
    from public.inpatient_episodes ie
    where ie.patient_mrn = pg_catalog.btrim(p_patient_mrn)
      and ie.admission_date = p_admission_date;
  end if;

  if v_episode.period_id is distinct from p_period_id then
    raise exception 'Episode rawat inap tersebut sudah tercatat pada periode lain';
  end if;

  return query select v_episode.id, v_episode.episode_code;
end;
$function$;

revoke all on function public.get_or_create_inpatient_episode(uuid, text, date)
  from public, anon, authenticated;
grant execute on function public.get_or_create_inpatient_episode(uuid, text, date)
  to authenticated;

-- This is a trigger-only helper; API clients must not invoke it as an RPC.
revoke all on function public.generate_inpatient_episode_code()
  from public, anon, authenticated;
alter function public.generate_inpatient_episode_code()
  set search_path = '';
