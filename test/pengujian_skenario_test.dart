import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:roombook/data/data_simulasi.dart';
import 'package:roombook/main.dart';
import 'package:roombook/pages/form_reservasi_page.dart';
import 'package:roombook/pages/halaman_utama.dart';
import 'package:roombook/services/layanan_firestore.dart';
import 'package:roombook/utils/validasi_auth.dart';

/// Pengujian terstruktur 4 kondisi wajib + verifikasi regresi perbaikan bug
/// Minggu 14 (BUG-01 s.d. BUG-04):
/// 1. Input benar (happy path)
/// 2. Input salah (validasi & aturan bisnis)
/// 3. Data kosong (empty state & reset filter)
/// 4. Koneksi gagal (offline/galat stream, gagal tulis, & tombol Coba Lagi)
void main() {
  void ukuranPonsel(WidgetTester tester) {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
  }

  Reservasi contohReservasi({
    String id = 'res-1',
    String ruang = 'Ruang Seminar A',
    String tujuan = 'Seminar kewirausahaan digital',
    String status = 'Menunggu',
  }) {
    return Reservasi(
      idReservasi: id,
      idPengguna: 'uid-simulasi',
      idRuang: 'ruang-seminar-a',
      namaRuang: ruang,
      tanggal: '18/11/2026',
      jamMulai: '08.00',
      jamSelesai: '10.00',
      peserta: 15,
      tujuan: tujuan,
      status: status,
      dibuatPada: DateTime(2026, 11, 14, 9, 0),
    );
  }

  // ---------------------------------------------------------------------------
  // KONDISI 1: INPUT BENAR (HAPPY PATH)
  // ---------------------------------------------------------------------------
  group('Kondisi 1 — Input benar (happy path)', () {
    testWidgets('TC-04: batal hapus mempertahankan data, konfirmasi Hapus menghapusnya',
        (tester) async {
      ukuranPonsel(tester);
      final layanan = LayananMemori(reservasiAwal: [contohReservasi()]);
      await tester.pumpWidget(
        RoomBookApp(halamanAwal: HalamanUtama(layanan: layanan)),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Reservasi Saya').last);
      await tester.pumpAndSettle();
      expect(find.text('Ruang Seminar A'), findsOneWidget);

      // Buka menu aksi -> Hapus -> klik Batal: data tidak terhapus.
      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hapus'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
      expect(find.text('Ruang Seminar A'), findsOneWidget);
      expect(layanan.daftarReservasiSaatIni.length, 1);

      // Ulangi -> klik Hapus pada dialog: data terhapus dan SnackBar muncul.
      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hapus'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Hapus'));
      await tester.pumpAndSettle();

      expect(find.text('Reservasi dihapus.'), findsOneWidget);
      expect(layanan.daftarReservasiSaatIni, isEmpty);
    });
  });

  // ---------------------------------------------------------------------------
  // KONDISI 2: INPUT SALAH (VALIDASI & ATURAN BISNIS)
  // ---------------------------------------------------------------------------
  group('Kondisi 2 — Input salah (validasi & aturan bisnis)', () {
    test('TC-02: kode kesalahan login & jaringan dipetakan ke pesan jelas', () {
      expect(pesanKesalahanAuth('wrong-password'), 'Email atau password salah');
      expect(pesanKesalahanAuth('invalid-credential'), 'Email atau password salah');
      expect(
        pesanKesalahanAuth('network-request-failed'),
        'Tidak dapat terhubung. Periksa koneksi internet.',
      );
    });

    testWidgets('TC-03: simpan form kosong ditolak dengan pesan per kolom',
        (tester) async {
      ukuranPonsel(tester);
      final layanan = LayananMemori(reservasiAwal: const []);
      await tester.pumpWidget(
        RoomBookApp(halamanAwal: FormReservasiPage(layanan: layanan)),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilledButton, 'Kirim'));
      await tester.pumpAndSettle();

      expect(find.text('Pilih ruang'), findsOneWidget);
      expect(find.text('Tanggal wajib diisi'), findsOneWidget);
      expect(find.text('Pilih jam'), findsOneWidget);
      expect(find.text('Jumlah peserta wajib diisi'), findsOneWidget);
      expect(find.text('Tujuan kegiatan wajib diisi'), findsOneWidget);
      expect(layanan.daftarReservasiSaatIni, isEmpty);
    });

    testWidgets(
        'TC-05 (verifikasi BUG-04): ganti ruang ke kapasitas lebih kecil langsung memvalidasi peserta',
        (tester) async {
      ukuranPonsel(tester);
      final layanan = LayananMemori(reservasiAwal: const []);
      await tester.pumpWidget(
        RoomBookApp(
          halamanAwal: FormReservasiPage(
            layanan: layanan,
            idRuangAwal: 'ruang-seminar-a', // kapasitas 40
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Isi 30 peserta (valid untuk Ruang Seminar A berkapasitas 40).
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Jumlah peserta'),
        '30',
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Melebihi kapasitas'), findsNothing);

      // Ganti ke Ruang Rapat 3 (kapasitas 12) tanpa menekan Kirim dulu.
      await tester.tap(find.byType(DropdownButtonFormField<Ruang>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ruang Rapat 3 (12)').last);
      await tester.pumpAndSettle();

      expect(find.text('Melebihi kapasitas ruang (12)'), findsOneWidget);
    });
  });

  // ---------------------------------------------------------------------------
  // KONDISI 3: DATA KOSONG (EMPTY STATE)
  // ---------------------------------------------------------------------------
  group('Kondisi 3 — Data kosong (empty state)', () {
    testWidgets('TC-06a: akun baru tanpa reservasi menampilkan pesan kosong di Beranda & Riwayat',
        (tester) async {
      ukuranPonsel(tester);
      final layanan = LayananMemori(reservasiAwal: const []);
      await tester.pumpWidget(
        RoomBookApp(halamanAwal: HalamanUtama(layanan: layanan)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Total 0 reservasi'), findsOneWidget);
      expect(find.text('Belum ada reservasi'), findsOneWidget);

      await tester.tap(find.text('Reservasi Saya').last);
      await tester.pumpAndSettle();
      expect(find.textContaining('Belum ada reservasi'), findsOneWidget);
      expect(find.text('Reset Filter'), findsNothing);
    });

    testWidgets('TC-06b (verifikasi BUG-03): hasil cari nihil menyediakan tombol Reset Filter',
        (tester) async {
      ukuranPonsel(tester);
      final layanan = LayananMemori(reservasiAwal: [contohReservasi()]);
      await tester.pumpWidget(
        RoomBookApp(halamanAwal: HalamanUtama(layanan: layanan)),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Reservasi Saya').last);
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'ruang-khayalan');
      await tester.pumpAndSettle();
      expect(find.textContaining('Tidak ada reservasi yang cocok'), findsOneWidget);
      expect(find.text('Reset Filter'), findsOneWidget);

      // Menekan Reset Filter mengembalikan daftar reservasi.
      await tester.tap(find.text('Reset Filter'));
      await tester.pumpAndSettle();
      expect(find.text('Ruang Seminar A'), findsOneWidget);
    });

    testWidgets('TC-06c: koleksi rooms kosong ditangani aman di Form Reservasi',
        (tester) async {
      ukuranPonsel(tester);
      final layanan = LayananMemori(ruangAwal: const [], reservasiAwal: const []);
      await tester.pumpWidget(
        RoomBookApp(halamanAwal: FormReservasiPage(layanan: layanan)),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Belum ada ruang tersedia untuk dipesan.'),
        findsOneWidget,
      );
      expect(find.text('Coba Lagi'), findsOneWidget);
    });
  });

  // ---------------------------------------------------------------------------
  // KONDISI 4: KONEKSI GAGAL (ERROR STATE & PEMULIHAN)
  // ---------------------------------------------------------------------------
  group('Kondisi 4 — Koneksi gagal (error state & pemulihan)', () {
    testWidgets(
        'TC-07a (verifikasi BUG-01 & BUG-03): FormReservasiPage tangani galat stream & pulih lewat Coba Lagi',
        (tester) async {
      ukuranPonsel(tester);
      final layanan = LayananMemori(gagalMuat: true);
      await tester.pumpWidget(
        RoomBookApp(halamanAwal: FormReservasiPage(layanan: layanan)),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Gagal memuat daftar ruang'), findsOneWidget);
      expect(find.text('Coba Lagi'), findsOneWidget);

      // Simulasi koneksi pulih lalu tekan Coba Lagi.
      layanan.aturSimulasiGagal(gagalMuat: false);
      await tester.tap(find.text('Coba Lagi'));
      await tester.pumpAndSettle();

      expect(find.text('Ruang'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Kirim'), findsOneWidget);
    });

    testWidgets(
        'TC-07b (verifikasi BUG-02 & BUG-03): HalamanUtama aman saat offline & semua tab pulih lewat Coba Lagi',
        (tester) async {
      ukuranPonsel(tester);
      final layanan = LayananMemori(
        reservasiAwal: [contohReservasi()],
        gagalMuat: true,
      );
      await tester.pumpWidget(
        RoomBookApp(halamanAwal: HalamanUtama(layanan: layanan)),
      );
      await tester.pumpAndSettle();

      // Tidak ada unhandled exception dari isiRuangAwalJikaKosong() (BUG-02).
      expect(tester.takeException(), isNull);
      expect(
        find.textContaining('Gagal memuat data dari Firestore'),
        findsOneWidget,
      );
      expect(find.text('Coba Lagi'), findsWidgets);

      // Pindah ke tab Daftar Ruang: pesan galat + tombol Coba Lagi tampil.
      await tester.tap(find.text('Ruang').last);
      await tester.pumpAndSettle();
      expect(find.textContaining('Gagal memuat daftar ruang'), findsOneWidget);

      // Pindah ke tab Reservasi Saya: pesan galat + tombol Coba Lagi tampil.
      await tester.tap(find.text('Reservasi Saya').last);
      await tester.pumpAndSettle();
      expect(find.textContaining('Gagal memuat reservasi'), findsOneWidget);

      // Koneksi pulih -> tekan Coba Lagi -> data reservasi muncul kembali.
      layanan.aturSimulasiGagal(gagalMuat: false);
      await tester.tap(find.text('Coba Lagi'));
      await tester.pumpAndSettle();
      expect(find.text('Ruang Seminar A'), findsOneWidget);
    });

    testWidgets(
        'TC-08a: gagal koneksi saat menekan Kirim menampilkan SnackBar & mengaktifkan tombol kembali',
        (tester) async {
      ukuranPonsel(tester);
      final layanan = LayananMemori(
        reservasiAwal: const [],
        gagalTulis: true,
      );
      await tester.pumpWidget(
        RoomBookApp(
          halamanAwal: FormReservasiPage(
            layanan: layanan,
            reservasiAwal: contohReservasi(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilledButton, 'Simpan Perubahan'));
      await tester.pumpAndSettle();

      expect(
        find.text('Gagal menyimpan ke Firestore. Periksa koneksi dan Rules.'),
        findsOneWidget,
      );
      final tombol = tester.widget<FilledButton>(find.byType(FilledButton));
      expect(tombol.onPressed, isNotNull);
    });

    testWidgets(
        'TC-08b: gagal koneksi saat menghapus menampilkan SnackBar dan data tetap utuh',
        (tester) async {
      ukuranPonsel(tester);
      final layanan = LayananMemori(
        reservasiAwal: [contohReservasi()],
        gagalTulis: true,
      );
      await tester.pumpWidget(
        RoomBookApp(halamanAwal: HalamanUtama(layanan: layanan)),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Reservasi Saya').last);
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hapus'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Hapus'));
      await tester.pumpAndSettle();

      expect(
        find.text('Gagal menghapus. Periksa koneksi dan Rules.'),
        findsOneWidget,
      );
      expect(layanan.daftarReservasiSaatIni.length, 1);
    });
  });
}
