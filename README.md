# RoomBook — Aplikasi Reservasi Ruang Multi-Role (Mobile & Web)

Aplikasi reservasi ruang kampus lintas platform (**Mobile & Web**) yang dibangun dari satu basis kode **Flutter** dengan backend **Firebase Spark** (Authentication, Cloud Firestore, dan Firebase Hosting). Repository ini merupakan **proyek acuan dan contoh standar dokumentasi (`README.md`)** untuk mata kuliah **Mobile and Web Application Development** (Program Studi Sistem Informasi, UNISBANK).

- **Demo Web Publik (Firebase Hosting):** https://orderruangan.web.app
- **Repository GitHub:** https://github.com/iggbudi/orderruangan
- **Status Verifikasi:** Flutter `3.27.1` (Dart `3.6.0`), `firebase_core` `5.1.0`, `firebase_auth` `7.0.1`, `cloud_firestore` `7.1.0` — `flutter analyze` bersih (**0 peringatan**), **51 test lulus** (unit + widget test), dan `flutter build web --release` berhasil.

> **Catatan untuk Mahasiswa:** Anda dapat menggunakan struktur `README.md` ini sebagai templat dokumentasi repository proyek studi kasus masing-masing untuk pengumpulan Minggu 15 dan demo UAS Minggu 16. Ganti seluruh nama aplikasi, deskripsi masalah, peran, koleksi Firestore, tangkapan layar, dan tautan `https://*.web.app` sesuai studi kasus Anda sendiri.

---

## 1. Masalah & Solusi

Pengajuan peminjaman ruang kampus secara manual (chat atau formulir kertas) sering menimbulkan jadwal bentrok, status persetujuan tidak transparan, dan pengelola tidak memiliki ringkasan utilisasi ruang yang akurat. **RoomBook** menyelesaikan alur tersebut secara *end-to-end* untuk dua kelompok peran:

| Peran (`users.peran`) | Antarmuka | Fitur Utama |
|---|---|---|
| **Pemohon** (`mahasiswa` / `dosen`) | `HalamanUtama` (3 tab) | **Beranda** (ringkasan status pribadi + panduan langkah), **Daftar Ruang** (kapasitas, fasilitas, blokir otomatis ruang berstatus `perbaikan`), **Form Reservasi** (validasi kapasitas & pencegahan bentrok jadwal), **Reservasi Saya** (pencarian, filter chip status, ubah/hapus saat `Menunggu`, baca catatan keputusan pengelola). |
| **Pengelola** (`admin`) | `HalamanAdmin` (3 tab) | **Dashboard Bisnis** (4 KPI: Total Pengajuan, Perlu Keputusan, *Approval Rate* %, Total Peserta Terlayani, grafik batang utilisasi ruang, kesehatan aset, pintasan antrean), **Persetujuan** (Setujui dengan cek bentrok ulang + catatan opsional, Tolak wajib alasan ≥ 5 karakter), **Kelola Ruang** (tambah/ubah master ruang & sakelar cepat `tersedia` ↔ `perbaikan`). |

---

## 2. Arsitektur, Skema Data, & Keamanan

### Tech Stack (Paket Gratis Firebase Spark)
- **Frontend:** Flutter `3.27.1` (Material 3, responsif mobile & web: `NavigationBar` ↔ `NavigationRail` pada breakpoint `600 px`, daftar 1 kolom ↔ grid 2 kolom pada `860 px`, serta `IndexedStack`).
- **Autentikasi:** Firebase Authentication (Email/Password).
- **Database:** Cloud Firestore dengan cache lokal multi-tab (`WebPersistentMultipleTabManager`) dan *long-polling* untuk kestabilan jaringan web.
- **Hosting:** Firebase Hosting (`firebase.json` mengarah ke `build/web` dengan *SPA rewrite* ke `/index.html`).

### Koleksi Cloud Firestore
1. **`users/{uid}`** — profil pengguna (`id_pengguna`, `nama_lengkap`, `email`, `nomor_telepon`, `peran`, `dibuat_pada`).
2. **`rooms/{id_ruang}`** — master ruang (`id_ruang`, `nama_ruang`, `lokasi_gedung`, `lantai`, `kapasitas`, `fasilitas`, `status`: `tersedia` / `perbaikan`). Otomatis diisi 4 ruang awal (*auto-seed*) saat koleksi masih kosong.
3. **`reservations/{id_reservasi}`** — transaksi peminjaman (`id_pengguna`, `id_ruang`, `nama_ruang`, `nama_pemohon`, `tanggal`, `jam_mulai`, `jam_selesai`, `jumlah_peserta`, `tujuan`, `status`: `Menunggu` / `Disetujui` / `Ditolak`, `dibuat_pada`, `diubah_pada`, `catatan_admin`, `diputuskan_oleh`, `diputuskan_pada`).

### Keamanan Multi-Role (RBAC 3 Lapis)
1. **UI (`GerbangPeran`):** memisahkan rute `HalamanUtama` (Pemohon) dan `HalamanAdmin` (Pengelola) secara *real-time* dari `users/{uid}.peran`.
2. **Layanan (`LayananFirestore`):** memverifikasi kepemilikan, penguncian status (`Menunggu` saja yang boleh diubah/dihapus pemohon), serta hak admin sebelum menulis ke Firestore.
3. **Server (`firestore.rules`):** menegakkan RBAC di sisi server dan mencegah ***privilege escalation*** (pengguna baru dilarang mendaftar atau mengubah perannya sendiri menjadi `admin`).

---

## 3. Cara Menjalankan Lokal

### Prasyarat
- Flutter SDK (`>= 3.27.0`, Dart `^3.6.0`)
- Browser Google Chrome (untuk uji web lokal)
- Node.js + Firebase CLI (`npm install -g firebase-tools`) untuk deploy

### Langkah Menjalankan
1. Unduh dependensi:
   ```bash
   flutter pub get
   ```
2. Hubungkan konfigurasi proyek Firebase Anda pada `lib/firebase_options.dart`, aktifkan **Authentication → Email/Password**, buat database **Cloud Firestore `(default)`**, dan *publish* aturan dari `firestore.rules`.
3. Jalankan aplikasi di Chrome:
   ```bash
   flutter run -d chrome
   ```
4. Jalankan pemeriksaan kualitas kode dan seluruh 51 pengujian otomatis:
   ```bash
   flutter analyze
   flutter test
   ```

### Uji Lokal dengan Firebase Emulator (Opsional)
```bash
firebase emulators:start --only auth,firestore --project demo-roombook
flutter run -d chrome --dart-define=PAKAI_EMULATOR=true
```

---

## 4. Panduan Penggunaan & Aktivasi Akun Admin

### A. Alur Pemohon (`mahasiswa` / `dosen`)
1. Buka aplikasi (https://orderruangan.web.app) → klik **Daftar** dan buat akun baru (email valid + password minimal 6 karakter).
2. Setelah masuk pertama kali, koleksi `users` dan 4 ruang awal di `rooms` otomatis terbentuk.
3. Buka tab **Daftar Ruang** → pilih ruang berstatus **Tersedia** (ruang berstatus *Perbaikan* otomatis nonaktif).
4. Isi tanggal, slot jam, jumlah peserta (tidak melebihi kapasitas), dan tujuan (minimal 10 karakter) → klik **Kirim**.
5. Pantau pengajuan di tab **Reservasi Saya**: gunakan pencarian/filter chip, ubah atau hapus selama status masih `Menunggu`, dan baca **Catatan pengelola** setelah diputuskan.

### B. Mengaktifkan Akun Pengelola (`admin`)
Demi mencegah *privilege escalation*, pendaftaran lewat aplikasi selalu berperan `mahasiswa`. Untuk menjadikan satu akun sebagai pengelola:
1. Daftar akun baru seperti biasa melalui halaman **Daftar**.
2. Buka **Firebase Console → Cloud Firestore → koleksi `users` → dokumen `{uid}`**.
3. Ubah field `peran` dari `"mahasiswa"` menjadi `"admin"` (huruf kecil tanpa spasi), lalu *refresh* browser.

### C. Alur Pengelola (`admin`)
1. Masuk dengan akun ber-`peran: "admin"` → otomatis diarahkan ke **Dashboard Bisnis** (4 KPI operasional, *approval rate*, peserta terlayani, dan grafik utilisasi per ruang).
2. Buka tab **Persetujuan** → tinjau antrean `Menunggu` → klik **Setujui** (cek bentrok ulang + catatan opsional) atau **Tolak** (wajib isi alasan minimal 5 karakter).
3. Buka tab **Kelola Ruang** → tambah ruang baru, ubah detail ruang, atau geser sakelar status `tersedia` ↔ `perbaikan` (otomatis memblokir/membuka pemesanan di sisi pemohon).

---

## 5. Build & Deploy ke Firebase Hosting

Urutan lengkap perintah CLI untuk menayangkan proyek ke `https://<nama-site>.web.app`:

```bash
# 1. Pastikan kualitas kode & seluruh test lulus
flutter analyze
flutter test

# 2. Pasang Firebase CLI (sekali saja) & login (--reauth jika token kedaluwarsa / 401)
npm install -g firebase-tools
firebase login --reauth
firebase projects:list

# 3. Hubungkan proyek (.firebaserc) — salin .firebaserc.example atau gunakan:
firebase use --add

# 4. (Opsional) Buat Hosting Site khusus pada proyek yang sudah ada, lalu isi "site" di firebase.json
firebase hosting:sites:create <nama-site> --project <project-id>

# 5. (Jika database Firestore belum dibuat) Buat database (default) di Jakarta
firebase firestore:databases:create "(default)" --location asia-southeast2 --project <project-id>

# 6. Bangun versi produksi web & publikasikan Hosting + Security Rules
flutter build web --release
firebase deploy --only hosting,firestore:rules
```

Setelah deploy selesai, buka `https://<nama-site>.web.app` di jendela **Incognito**, uji login kedua peran, dan tekan **F5 (refresh)** untuk memastikan *SPA rewrite* berjalan tanpa 404.

---

## 6. Struktur Proyek

```text
roombook/
├── firebase.json                     # Konfigurasi Hosting (build/web + SPA rewrite) & Rules
├── firestore.rules                   # Aturan keamanan Cloud Firestore berbasis RBAC
├── .firebaserc.example               # Templat alias project ID Firebase
├── lib/
│   ├── main.dart                     # Inisialisasi Firebase, Firestore long-polling & Tema M3
│   ├── firebase_options.dart         # Konfigurasi koneksi proyek Firebase Web
│   ├── data/
│   │   └── data_simulasi.dart        # Model ERD: Pengguna, Ruang, Reservasi & data awal
│   ├── services/
│   │   └── layanan_firestore.dart    # Kontrak LayananRoomBook, LayananFirestore & LayananMemori
│   ├── utils/
│   │   ├── validasi_auth.dart        # Validasi email/password & pesan galat FirebaseAuth
│   │   ├── filter_reservasi.dart     # Pencarian lintas field, filter chip & hitungStatus
│   │   └── metrik_bisnis.dart        # Fungsi murni KPI & utilisasi Dashboard Bisnis
│   ├── widgets/
│   │   ├── keadaan_kosong.dart       # Empty/error state dengan aksi Coba Lagi / Reset Filter
│   │   └── lebar_konten.dart         # Pembatas lebar konten layar desktop
│   └── pages/
│       ├── cek_status_login.dart     # Stream authStateChanges -> MasukPage / GerbangPeran
│       ├── gerbang_peran.dart        # Router multi-role: HalamanUtama vs HalamanAdmin
│       ├── masuk_page.dart           # Halaman Masuk & Daftar
│       ├── halaman_utama.dart        # Navigasi Pemohon (NavigationBar <-> NavigationRail)
│       ├── beranda_page.dart         # Beranda Pemohon & ringkasan pribadi
│       ├── daftar_ruang_page.dart    # Katalog ruang (blokir otomatis ruang perbaikan)
│       ├── form_reservasi_page.dart  # Form dual-mode (Tambah & Ubah) + validasi kapasitas
│       ├── reservasi_saya_page.dart  # Riwayat pemohon, cari/filter, ubah/hapus & catatan admin
│       └── admin/
│           ├── halaman_admin.dart        # Navigasi Pengelola (3 tab responsif)
│           ├── dashboard_admin_page.dart # Dashboard Bisnis (4 KPI & grafik utilisasi)
│           ├── persetujuan_page.dart     # Antrean Setujui/Tolak lintas pengguna
│           └── kelola_ruang_page.dart    # CRUD master ruang & sakelar tersedia/perbaikan
└── test/                             # 7 berkas pengujian otomatis (51 unit & widget test)
    ├── masuk_page_test.dart
    ├── crud_reservasi_test.dart
    ├── alur_inti_test.dart
    ├── pencarian_filter_test.dart
    ├── pengujian_skenario_test.dart
    ├── multi_role_admin_test.dart
    └── widget_test.dart
```

---

## 7. Pengujian & Pemecahan Masalah Singkat

| Gejala | Solusi Cepat |
|---|---|
| `401 Unauthenticated` saat `firebase projects:list` | Jalankan `firebase login --reauth`. |
| `No databases found` / data gagal tersimpan | Buat database dengan `firebase firestore:databases:create "(default)" --location asia-southeast2` lalu deploy `firestore:rules`. |
| `operation-not-allowed` saat Daftar/Masuk | Aktifkan **Authentication → Sign-in method → Email/Password** di Firebase Console. |
| `permission-denied` saat Admin menyetujui/mengubah ruang | Jalankan `firebase deploy --only firestore:rules` dan pastikan field `users/{uid}.peran` tepat `"admin"`. |
| Halaman `404` saat *refresh* di `*.web.app` | Pastikan `firebase.json` memiliki `"rewrites": [{"source": "**", "destination": "/index.html"}]`. |

---

## 8. Tangkapan Layar *(Templat untuk Proyek Mahasiswa)*

> **Tips untuk Mahasiswa:** Tambahkan folder `docs/screenshots/` di repository proyek studi kasus Anda dan tampilkan minimal 4 tangkapan layar: (1) Tampilan Mobile Pemohon, (2) Tampilan Web Responsif, (3) Dashboard Bisnis & Persetujuan Admin, serta (4) Bukti `flutter test` lulus.

---

## Lisensi & Kredit

Disusun sebagai bahan ajar mata kuliah **Mobile and Web Application Development**, Program Studi Sistem Informasi, Universitas Stikubank (UNISBANK) Semarang.
