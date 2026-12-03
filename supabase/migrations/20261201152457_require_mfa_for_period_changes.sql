-- Require a verified TOTP/MFA session for any remuneration period update.
-- The existing permissive policies continue to enforce the application role;
-- this restrictive policy adds an AAL2 requirement on top of them.
drop policy if exists remuneration_periods_require_aal2_update on public.remuneration_periods;
create policy remuneration_periods_require_aal2_update
  on public.remuneration_periods
  as restrictive
  for update
  to authenticated
  using ((select auth.jwt() ->> 'aal') = 'aal2')
  with check ((select auth.jwt() ->> 'aal') = 'aal2');
