-- Capture shift start from Jakarta server time and let employees finish their own shift from Input Tindakan.
create or replace function private.force_live_shift_start()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $fn$
declare v_now timestamp without time zone;
begin
  v_now := timezone('Asia/Jakarta', now());
  new.shift_date := v_now::date;
  new.start_time := v_now::time;
  new.actual_start_time := v_now::time;
  new.end_time := null;
  new.actual_end_time := null;
  new.actual_hours := 0;
  return new;
end;
$fn$;
revoke all on function private.force_live_shift_start() from public, anon;
grant execute on function private.force_live_shift_start() to authenticated;

drop trigger if exists shifts_force_live_start on public.shift_registrations;
create trigger shifts_force_live_start
before insert on public.shift_registrations
for each row execute function private.force_live_shift_start();

create or replace function public.finish_own_shift(p_period_id uuid, p_end_time time without time zone)
returns public.shift_registrations
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_employee_id uuid;
  v_shift public.shift_registrations%rowtype;
  v_now timestamp without time zone;
  v_end timestamp without time zone;
  v_start timestamp without time zone;
  v_hours numeric;
begin
  if (select auth.uid()) is null then
    raise exception 'Sesi login tidak valid.';
  end if;
  if p_end_time is null then
    raise exception 'Waktu selesai jaga wajib diisi.';
  end if;
  select employee_id into v_employee_id
  from public.profiles
  where user_id = (select auth.uid()) and is_active = true;
  if v_employee_id is null then
    raise exception 'Akun belum terhubung ke Master Data Pegawai.';
  end if;
  if not exists (select 1 from public.remuneration_periods where id = p_period_id and status = 'open') then
    raise exception 'Periode klaim tidak sedang dibuka.';
  end if;
  v_now := timezone('Asia/Jakarta', now());
  select * into v_shift
  from public.shift_registrations
  where employee_id = v_employee_id
    and period_id = p_period_id
    and status = 'submitted'
    and actual_end_time is null
    and shift_date >= v_now::date - 1
  order by created_at desc
  limit 1
  for update;
  if not found then
    raise exception 'Tidak ditemukan pencatatan jaga aktif yang dapat diselesaikan.';
  end if;
  v_start := v_shift.shift_date + coalesce(v_shift.actual_start_time, v_shift.start_time);
  v_end := v_shift.shift_date + p_end_time;
  if v_end <= v_start then
    v_end := v_end + interval '1 day';
  end if;
  if v_end > v_now then
    raise exception 'Waktu selesai jaga tidak boleh melebihi waktu sekarang.';
  end if;
  if v_end - v_start > interval '24 hours' then
    raise exception 'Durasi jaga tidak boleh melebihi 24 jam.';
  end if;
  v_hours := round((extract(epoch from (v_end - v_start)) / 3600)::numeric, 2);
  update public.shift_registrations
  set end_time = p_end_time,
      actual_end_time = p_end_time,
      actual_hours = v_hours
  where id = v_shift.id
  returning * into v_shift;
  return v_shift;
end;
$fn$;
revoke all on function public.finish_own_shift(uuid, time without time zone) from public, anon;
grant execute on function public.finish_own_shift(uuid, time without time zone) to authenticated;
