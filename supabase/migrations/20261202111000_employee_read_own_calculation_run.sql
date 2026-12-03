create policy calculation_runs_employee_read_own
on public.calculation_runs
for select to authenticated
using (
  (select private.jwt_app_role()) = 'employee'
  and exists (
    select 1 from public.remuneration_items ri
    where ri.calculation_run_id = calculation_runs.id
      and ri.employee_id = (select private.current_employee_id())
  )
);
grant select, insert on public.calculation_runs to authenticated;
grant select, insert on public.remuneration_items to authenticated;
