-- Jalankan hanya setelah akun administrator pertama berhasil dibuat melalui Supabase Auth.
-- Akun Super Admin resmi Portal Transparansi Klaim UPTD Puskesmas Senayang.
-- Jalankan dari Supabase SQL Editor dengan akses project owner.

update public.profiles
set app_role = 'super_admin',
    is_active = true,
    display_name = coalesce(display_name, 'Super Administrator'),
    updated_at = now()
where user_id = (
  select id
  from auth.users
  where lower(email) = lower('puskesmassenayang@yahoo.com')
);

-- Pastikan profil akun resmi telah menjadi Super Admin:
select p.user_id, u.email, p.app_role, p.is_active
from public.profiles p
join auth.users u on u.id = p.user_id
where lower(u.email) = lower('puskesmassenayang@yahoo.com');
