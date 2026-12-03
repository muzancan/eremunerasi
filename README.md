# Portal Transparansi Klaim — UPTD Puskesmas Senayang

Aplikasi internal untuk pencatatan, pengajuan, verifikasi, dan transparansi klaim aktivitas petugas. Aplikasi ini **bukan** sistem penggajian atau pembayaran honorarium.

## Stack
- Next.js App Router + TypeScript
- Tailwind CSS
- Supabase Auth, PostgreSQL, Row Level Security (RLS), dan private Storage
- Lucide icons

## Modul yang tersedia
- Login email dan kata sandi
- Dashboard sesuai hak akses
- Master data pegawai, periode klaim, aktivitas, dan jenis shift
- Pengajuan klaim kontribusi dengan bukti pendukung
- Pencatatan shift dan episode pelayanan
- Verifikasi, penolakan dengan alasan, dan stempel waktu/verifikator
- Transparansi riwayat klaim
- Pengelolaan role dan penautan akun ke data pegawai (admin)
- Audit trail perubahan data

## Role
- `super_admin`: kontrol tertinggi, role dan status akun
- `admin`: master data, periode, akun, dan operasional
- `verifier`: verifikasi klaim dan shift
- `leadership`: pemantauan dan rekap
- `employee`: pengajuan dan pemantauan klaim sendiri
- Role `treasurer` tersisa sebagai nilai legacy pada beberapa kebijakan lama, tetapi modul pembayaran tidak tersedia.

## Menjalankan lokal
1. Pastikan Node.js 20.9+ tersedia.
2. Isi `.env.local` menggunakan Supabase URL dan publishable key.
3. Jalankan `npm install`.
4. Jalankan `npm run dev`, lalu buka http://localhost:3000.

## Keamanan
- RLS aktif pada seluruh tabel publik.
- Fungsi otorisasi dan pencarian employee ID berada pada schema privat.
- Bukti klaim disimpan pada bucket privat dengan kebijakan akses berbasis pemilik/role.
- Poin snapshot klaim ditetapkan ulang di database dari master aktivitas saat pengajuan.
- Klaim hanya dapat diajukan pada periode berstatus `open`.
- Perubahan status verifikasi mencatat pengguna dan waktu secara otomatis.
- Perubahan klaim dan master data dicatat di `audit_logs`.
- Akses ke tabel kalkulasi remunerasi, item remunerasi, transaksi nonkapitasi, dan approval legacy telah dicabut dari role authenticated.

## Status operasional
- Database dan skema sudah disiapkan; belum ada data pegawai, akun Auth, periode, master aktivitas, atau klaim produksi.
- Akun Super Admin pertama belum diprovisikan. Buat pengguna melalui Supabase Auth, kemudian jalankan skrip `supabase/bootstrap-first-super-admin.sql` setelah mengganti placeholder email dengan alamat yang tepat.
- Setelah akun dibuat, admin harus menautkan profil ke satu data pegawai melalui menu Manajemen Pengguna.
- Pengujian akses lintas-role secara end-to-end menunggu akun uji nyata per role. Jangan gunakan data pegawai fiktif pada produksi.
- Migration SQL lokal merekam perubahan keamanan/workflow; CLI Supabase belum terpasang pada PC ini sehingga status migration history belum disinkronkan dengan project remote.

## Prinsip
- Tidak menghitung gaji, honorarium, atau pembayaran.
- Tidak mengubah poin secara diam-diam; perubahan master dan verifikasi tercatat.
- Jangan pernah memasukkan service_role key ke browser atau repository.
- File `.env.local` tidak boleh di-commit.
