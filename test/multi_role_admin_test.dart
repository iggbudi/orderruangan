import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:roombook/data/data_simulasi.dart';
import 'package:roombook/main.dart';
import 'package:roombook/pages/admin/halaman_admin.dart';
import 'package:roombook/pages/gerbang_peran.dart';
import 'package:roombook/pages/halaman_utama.dart';
import 'package:roombook/services/layanan_firestore.dart';
import 'package:roombook/utils/metrik_bisnis.dart';

/// Pengujian Multi-Role (Pemohon & Admin), Alur Persetujuan (Approve/Reject),
/// Kelola Ruang, dan Dashboard Bisnis RoomBook.
void main() {
  const adminUser = Pengguna(
    idPengguna: 'uid-admin',
    namaLengkap: 'Pak Budi Pengelola',
    email: 'admin@unisbank.ac.id',
    peran: 'admin',
  );

  const mhsUser = Pengguna(
    idPengguna: 'uid-mhs',
    namaLengkap: 'Rani Mahasiswa',
    email: 'rani@unisbank.ac.id',
    peran: 'mahasiswa',
  );

  void ukuranLaptop(WidgetTester tester) {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
  }

  List<Reservasi> contohData() => [
        Reservasi(
          idReservasi: 'r-1',
          idPengguna: 'uid-mhs',
          namaPemohon: 'Rani Mahasiswa',
          idRuang: 'lab-komputer-2',
          namaRuang: 'Lab Komputer 2',
          tanggal: '20/11/2026',
          jamMulai: '08.00',
          jamSelesai: '10.00',
          peserta: 25,
          tujuan: 'Praktikum pengembangan web',
          status: 'Menunggu',
          dibuatPada: DateTime(2026, 11, 15, 9, 0),
        ),
        Reservasi(
          idReservasi: 'r-2',
          idPengguna: 'uid-mhs',
          namaPemohon: 'Rani Mahasiswa',
          idRuang: 'ruang-seminar-a',
          namaRuang: 'Ruang Seminar A',
          tanggal: '21/11/2026',
          jamMulai: '10.00',
          jamSelesai: '12.00',
          peserta: 35,
          tujuan: 'Seminar kewirausahaan digital',
          status: 'Disetujui',
          catatanAdmin: 'Kunci diambil di TU',
          diputuskanOleh: 'Pak Budi Pengelola',
          dibuatPada: DateTime(2026, 11, 14, 9, 0),
        ),
        Reservasi(
          idReservasi: 'r-3',
          idPengguna: 'uid-lain',
          namaPemohon: 'Andi Dosen',
          idRuang: 'lab-komputer-2',
          namaRuang: 'Lab Komputer 2',
          tanggal: '22/11/2026',
          jamMulai: '13.00',
          jamSelesai: '15.00',
          peserta: 20,
          tujuan: 'Ujian praktikum semester',
          status: 'Ditolak',
          catatanAdmin: 'Jadwal bentrok pemeliharaan PC',
          diputuskanOleh: 'Pak Budi Pengelola',
          dibuatPada: DateTime(2026, 11, 13, 9, 0),
        ),
      ];

  group('Logika metrik bisnis & otorisasi', () {
    test('hitungMetrikBisnis menghitung KPI, approval rate, dan utilisasi ruang', () {
      final ruang = [
        daftarRuangAwal[0],
        daftarRuangAwal[2],
        daftarRuangAwal[3].copyWith(status: 'perbaikan'),
      ];
      final m = hitungMetrikBisnis(reservasi: contohData(), ruang: ruang);

      expect(m.totalPengajuan, 3);
      expect(m.menunggu, 1);
      expect(m.disetujui, 1);
      expect(m.ditolak, 1);
      expect(m.tingkatPersetujuan, 50.0);
      expect(m.totalPesertaTerlayani, 35);
      expect(m.ruangTersedia, 2);
      expect(m.ruangPerbaikan, 1);
      expect(m.utilisasiPerRuang.first.namaRuang, 'Lab Komputer 2');
      expect(m.utilisasiPerRuang.first.totalPengajuan, 2);
    });

    test('pemohon non-admin ditolak saat memanggil putuskanReservasi atau ubahStatusRuang', () async {
      final layanan = LayananMemori(
        penggunaAwal: mhsUser,
        reservasiAwal: contohData(),
      );

      await expectLater(
        () => layanan.putuskanReservasi(
          idReservasi: 'r-1',
          statusBaru: 'Disetujui',
        ),
        throwsA(isA<OperasiDitolakException>()),
      );
      await expectLater(
        () => layanan.ubahStatusRuang(
          idRuang: 'lab-komputer-2',
          statusBaru: 'perbaikan',
        ),
        throwsA(isA<OperasiDitolakException>()),
      );
    });
  });

  group('Perutean Multi-Role (GerbangPeran)', () {
    testWidgets('peran mahasiswa diarahkan ke HalamanUtama pemohon', (tester) async {
      ukuranLaptop(tester);
      final layanan = LayananMemori(
        penggunaAwal: mhsUser,
        reservasiAwal: contohData(),
      );
      await tester.pumpWidget(
        RoomBookApp(halamanAwal: GerbangPeran(layanan: layanan)),
      );
      await tester.pumpAndSettle();

      expect(find.byType(HalamanUtama), findsOneWidget);
      expect(find.byType(HalamanAdmin), findsNothing);
    });

    testWidgets('peran admin diarahkan ke HalamanAdmin dan melihat Dashboard Bisnis', (tester) async {
      ukuranLaptop(tester);
      final layanan = LayananMemori(
        penggunaAwal: adminUser,
        reservasiAwal: contohData(),
      );
      await tester.pumpWidget(
        RoomBookApp(halamanAwal: GerbangPeran(layanan: layanan)),
      );
      await tester.pumpAndSettle();

      expect(find.byType(HalamanAdmin), findsOneWidget);
      expect(find.text('Dashboard Bisnis'), findsOneWidget);
      expect(find.text('Total Pengajuan'), findsOneWidget);
      expect(find.text('Tingkat Persetujuan'), findsOneWidget);
      expect(find.text('50%'), findsOneWidget);
      expect(find.text('35'), findsOneWidget);
    });
  });

  group('Alur Persetujuan (Approve / Reject) & Kelola Ruang', () {
    testWidgets('admin dapat menyetujui reservasi beserta catatan dan KPI langsung terbarui', (tester) async {
      ukuranLaptop(tester);
      final layanan = LayananMemori(
        penggunaAwal: adminUser,
        reservasiAwal: contohData(),
      );
      await tester.pumpWidget(
        RoomBookApp(halamanAwal: HalamanAdmin(layanan: layanan)),
      );
      await tester.pumpAndSettle();

      // Pindah ke tab Persetujuan (default filter: Menunggu).
      await tester.tap(find.text('Persetujuan'));
      await tester.pumpAndSettle();
      expect(find.text('Lab Komputer 2'), findsOneWidget);
      expect(find.text('Pemohon: Rani Mahasiswa'), findsOneWidget);

      // Klik Setujui -> isi catatan -> konfirmasi.
      await tester.tap(find.text('Setujui'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField).last,
        'Disetujui, harap jaga kebersihan lab',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Setujui'));
      await tester.pumpAndSettle();

      expect(
        find.text('Reservasi berhasil diubah menjadi Disetujui.'),
        findsOneWidget,
      );
      final diperbarui = layanan.daftarReservasiSaatIni
          .firstWhere((r) => r.idReservasi == 'r-1');
      expect(diperbarui.status, 'Disetujui');
      expect(diperbarui.catatanAdmin, 'Disetujui, harap jaga kebersihan lab');
    });

    testWidgets('admin menolak reservasi mewajibkan alasan penolakan dan tampil di sisi pemohon', (tester) async {
      ukuranLaptop(tester);
      final layanan = LayananMemori(
        penggunaAwal: adminUser,
        reservasiAwal: contohData(),
      );
      await tester.pumpWidget(
        RoomBookApp(halamanAwal: HalamanAdmin(layanan: layanan)),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Persetujuan'));
      await tester.pumpAndSettle();

      // Klik Tolak -> tekan Tolak tanpa mengisi alasan -> validasi menolak.
      await tester.tap(find.text('Tolak'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Tolak'));
      await tester.pumpAndSettle();
      expect(find.text('Minimal 5 karakter'), findsOneWidget);

      // Isi alasan -> tekan Tolak -> berhasil ditolak.
      await tester.enterText(
        find.byType(TextFormField),
        'Ruang dipakai rapat akreditasi prodi',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Tolak'));
      await tester.pumpAndSettle();

      final ditolak = layanan.daftarReservasiSaatIni
          .firstWhere((r) => r.idReservasi == 'r-1');
      expect(ditolak.status, 'Ditolak');
      expect(ditolak.catatanAdmin, 'Ruang dipakai rapat akreditasi prodi');

      // Cek dari sisi pemohon: catatan penolakan tampil di Reservasi Saya.
      layanan.aturPengguna(mhsUser);
      await tester.pumpWidget(
        RoomBookApp(halamanAwal: HalamanUtama(layanan: layanan)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reservasi Saya').last);
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Ruang dipakai rapat akreditasi prodi'),
        findsOneWidget,
      );
    });

    testWidgets('admin mengubah status ruang ke perbaikan memblokir pemesanan di sisi pemohon', (tester) async {
      ukuranLaptop(tester);
      final layanan = LayananMemori(
        penggunaAwal: adminUser,
        reservasiAwal: contohData(),
      );
      await tester.pumpWidget(
        RoomBookApp(halamanAwal: HalamanAdmin(layanan: layanan)),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Kelola Ruang'));
      await tester.pumpAndSettle();

      // Matikan sakelar ruang pertama (Lab Komputer 1 atau Ruang Seminar A).
      await tester.tap(find.byType(Switch).first);
      await tester.pumpAndSettle();
      expect(find.textContaining('perbaikan'), findsWidgets);

      // Cek dari sisi pemohon di Daftar Ruang: badge Perbaikan tampil.
      layanan.aturPengguna(mhsUser);
      await tester.pumpWidget(
        RoomBookApp(halamanAwal: HalamanUtama(layanan: layanan)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ruang').last);
      await tester.pumpAndSettle();

      expect(find.text('Perbaikan'), findsOneWidget);
    });
  });
}
