drop policy if exists remuneration_items_read_own_or_staff on public.remuneration_items;
create policy remuneration_items_read_own
on public.remuneration_items
for select to authenticated
using (
  employee_id = (select private.current_employee_id())
  and (select private.jwt_app_role()) = 'employee'
);
