alter table public.contributions
  add column if not exists delegated_from_employee_id uuid null
    references public.employees(id) on delete set null,
  add column if not exists delegation_reason text null;

comment on column public.contributions.delegated_from_employee_id is
  'Pegawai pemilik tugas asal sebelum dilimpahkan; employee_id tetap menyimpan pelaksana aktual penerima poin.';

comment on column public.contributions.delegation_reason is
  'Alasan pelimpahan tugas untuk kebutuhan verifikasi dan audit.';
