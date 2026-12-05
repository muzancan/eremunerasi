import type { Metadata } from "next";
import "./globals.css";
import SessionGuard from "@/components/session-guard";
import UiSoundProvider from "@/components/ui-sound-provider";

export const metadata: Metadata = {
  title: "Portal Transparansi Klaim | UPTD Puskesmas Senayang",
  description: "Portal pencatatan, pengajuan, verifikasi, dan transparansi klaim aktivitas petugas UPTD Puskesmas Senayang, Kabupaten Lingga.",
};

export default function RootLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  return (
    <html lang="id">
      <body>
        <SessionGuard />
        {children}
        <UiSoundProvider />
      </body>
    </html>
  );
}

