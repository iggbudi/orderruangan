import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:roombook/data/data_simulasi.dart';
import 'package:roombook/main.dart';
import 'package:roombook/pages/halaman_utama.dart';
import 'package:roombook/pages/reservasi_saya_page.dart';
import 'package:roombook/services/layanan_firestore.dart';

/// Pengujian fitur Update (Ubah) dan Delete (Hapus) — Minggu 11.
void main() {
  void ukuranPonsel(WidgetTester tester) {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
  }

  Future<void> bukaReservasiSaya(WidgetTester tester) async {
    await tester.tap(find.text('Reservasi Saya').last);
    await tester.pumpAndSettle();
  }

  group('Widget: aksi Ubah dan Hapus pada Reservasi Saya', () {
    testWidgets('Ubah: form terisi data lama lalu menyimpan perubahan',
        (tester) async {
      ukuranPonsel(tester);
      final layanan = LayananMemori();
      await tester.pumpWidget(
        RoomBookApp(halamanAwal: HalamanUtama(layanan: layanan)),
      );
      await tester.pumpAndSettle();
      await bukaReservasiSaya(tester);

      // Buka menu aksi pada kartu pertama lalu pilih Ubah.
      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ubah'));
      await tester.pumpAndSettle();

      // Mode ubah: judul berubah dan isian lama langsung terisi.
      expect(find.text('Ubah Reservasi'), findsOneWidget);
      expect(find.text('16/11/2026'), findsOneWidget);
      expect(find.text('20'), findsOneWidget);
      expect(find.text('Rapat panitia seminar kampus'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Simpan Perubahan'),
          findsOneWidget);

      // Ubah jumlah peserta lalu simpan.
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Jumlah peserta'),
        '25',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Simpan Perubahan'));
      await tester.pumpAndSettle();

      expect(find.text('Perubahan reservasi tersimpan.'), findsOneWidget);
      expect(layanan.daftarReservasiSaatIni.single.peserta, 25);
      expect(layanan.daftarReservasiSaatIni.single.diubahPada, isNotNull);

      await bukaReservasiSaya(tester);
      expect(find.textContaining('pernah diubah'), findsOneWidget);
    });

    testWidgets('Hapus: dialog konfirmasi wajib disetujui lebih dulu',
        (tester) async {
      ukuranPonsel(tester);
      final layanan = LayananMemori();
      await tester.pumpWidget(
        RoomBookApp(halamanAwal: HalamanUtama(layanan: layanan)),
      );
      await tester.pumpAndSettle();
      await bukaReservasiSaya(tester);

      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hapus'));
      await tester.pumpAndSettle();

      expect(find.text('Hapus reservasi?'), findsOneWidget);
      expect(find.textContaining('tidak dapat dibatalkan'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilledButton, 'Hapus'));
      await tester.pumpAndSettle();

      expect(find.text('Reservasi dihapus.'), findsOneWidget);
      expect(layanan.daftarReservasiSaatIni, isEmpty);
      expect(find.textContaining('Belum ada reservasi'), findsOneWidget);
    });

    testWidgets('Hapus: menekan Batal membiarkan data tetap ada',
        (tester) async {
      ukuranPonsel(tester);
      final layanan = LayananMemori();
      await tester.pumpWidget(
        RoomBookApp(halamanAwal: HalamanUtama(layanan: layanan)),
      );
      await tester.pumpAndSettle();
      await bukaReservasiSaya(tester);

      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hapus'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Batal'));
      await tester.pumpAndSettle();

      expect(layanan.daftarReservasiSaatIni.length, 1);
      expect(find.text('Lab Komputer 2'), findsOneWidget);
      expect(find.text('Hapus reservasi?'), findsNothing);
    });

    testWidgets('Aksi dinonaktifkan bila status bukan "Menunggu"',
        (tester) async {
      ukuranPonsel(tester);
      final layanan = LayananMemori(
        reservasiAwal: [
          Reservasi(
            idReservasi: 'res-disetujui',
            idPengguna: 'uid-simulasi',
            idRuang: 'ruang-seminar-a',
            namaRuang: 'Ruang Seminar A',
            tanggal: '16/11/2026',
            jamMulai: '08.00',
            jamSelesai: '10.00',
            peserta: 30,
            tujuan: 'Seminar nasional sistem informasi',
            status: 'Disetujui',
            dibuatPada: DateTime(2026, 11, 14, 8, 0),
          ),
        ],
      );
      await tester.pumpWidget(
        RoomBookApp(halamanAwal: HalamanUtama(layanan: layanan)),
      );
      await tester.pumpAndSettle();
      await bukaReservasiSaya(tester);

      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();

      final ubah = tester.widget<PopupMenuItem<AksiReservasi>>(
        find.widgetWithText(PopupMenuItem<AksiReservasi>, 'Ubah'),
      );
      final hapus = tester.widget<PopupMenuItem<AksiReservasi>>(
        find.widgetWithText(PopupMenuItem<AksiReservasi>, 'Hapus'),
      );
      expect(ubah.enabled, isFalse);
      expect(hapus.enabled, isFalse);
    });
  });

  group('Aturan bisnis lapisan layanan', () {
    Reservasi contoh({
      String idPengguna = 'uid-simulasi',
      String status = 'Menunggu',
      String id = 'res-1',
    }) {
      return Reservasi(
        idReservasi: id,
        idPengguna: idPengguna,
        idRuang: 'lab-komputer-2',
        namaRuang: 'Lab Komputer 2',
        tanggal: '16/11/2026',
        jamMulai: '10.00',
        jamSelesai: '12.00',
        peserta: 20,
        tujuan: 'Rapat panitia seminar kampus',
        status: status,
        dibuatPada: DateTime(2026, 11, 14, 9, 0),
      );
    }

    test('ubahReservasi memperbarui field dan mencatat diubahPada', () async {
      final layanan = LayananMemori(reservasiAwal: [contoh()]);
      await layanan.ubahReservasi(
        idReservasi: 'res-1',
        ruang: daftarRuangAwal.first,
        tanggal: '20/11/2026',
        jamRentang: '13.00–15.00',
        peserta: 35,
        tujuan: 'Seminar kewirausahaan digital',
      );

      final hasil = layanan.daftarReservasiSaatIni.single;
      expect(hasil.namaRuang, 'Ruang Seminar A');
      expect(hasil.tanggal, '20/11/2026');
      expect(hasil.jam, '13.00–15.00');
      expect(hasil.peserta, 35);
      expect(hasil.diubahPada, isNotNull);
    });

    test('ubahReservasi menolak reservasi milik akun lain', () async {
      final layanan = LayananMemori(
        reservasiAwal: [contoh(idPengguna: 'uid-lain')],
      );
      expect(
        () => layanan.ubahReservasi(
          idReservasi: 'res-1',
          ruang: daftarRuangAwal.first,
          tanggal: '20/11/2026',
          jamRentang: '13.00–15.00',
          peserta: 10,
          tujuan: 'Rapat koordinasi BEM',
        ),
        throwsA(isA<OperasiDitolakException>()),
      );
    });

    test('hapusReservasi menolak status yang sudah diputuskan', () async {
      final layanan = LayananMemori(
        reservasiAwal: [contoh(status: 'Disetujui')],
      );
      expect(
        () => layanan.hapusReservasi('res-1'),
        throwsA(isA<OperasiDitolakException>()),
      );
      expect(layanan.daftarReservasiSaatIni.length, 1);
    });

    test('ubahReservasi menolak jadwal yang bentrok dengan reservasi lain',
        () async {
      final layanan = LayananMemori(
        reservasiAwal: [
          contoh(id: 'res-1'),
          contoh(
            id: 'res-2',
            idPengguna: 'uid-lain',
          ).copyWith(
            idRuang: 'ruang-seminar-a',
            namaRuang: 'Ruang Seminar A',
            tanggal: '20/11/2026',
            jamMulai: '13.00',
            jamSelesai: '15.00',
          ),
        ],
      );
      expect(
        () => layanan.ubahReservasi(
          idReservasi: 'res-1',
          ruang: daftarRuangAwal.first,
          tanggal: '20/11/2026',
          jamRentang: '13.00–15.00',
          peserta: 10,
          tujuan: 'Rapat koordinasi BEM',
        ),
        throwsA(isA<JadwalBentrokException>()),
      );
    });

    test('copyWith tidak mengubah identitas dan status reservasi', () {
      final awal = contoh();
      final baru = awal.copyWith(peserta: 40, tujuan: 'Rapat evaluasi tengah periode');
      expect(baru.idReservasi, awal.idReservasi);
      expect(baru.idPengguna, awal.idPengguna);
      expect(baru.status, 'Menunggu');
      expect(baru.bisaDiubah, isTrue);
      expect(contoh(status: 'Ditolak').bisaDiubah, isFalse);
    });
  });
}
