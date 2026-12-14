import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:roombook/data/data_simulasi.dart';
import 'package:roombook/main.dart';
import 'package:roombook/pages/halaman_utama.dart';
import 'package:roombook/services/layanan_firestore.dart';
import 'package:roombook/utils/filter_reservasi.dart';

/// Pengujian pencarian, filter status, ringkasan dashboard, dan tata letak
/// responsif (Minggu 13).
void main() {
  Reservasi contoh({
    required String id,
    required String ruang,
    required String tujuan,
    String tanggal = '16/11/2026',
    String status = 'Menunggu',
  }) {
    return Reservasi(
      idReservasi: id,
      idPengguna: 'uid-simulasi',
      idRuang: 'ruang-$id',
      namaRuang: ruang,
      tanggal: tanggal,
      jamMulai: '10.00',
      jamSelesai: '12.00',
      peserta: 10,
      tujuan: tujuan,
      status: status,
      dibuatPada: DateTime(2026, 11, 14, 9, 0),
    );
  }

  final dataUji = [
    contoh(id: 'a', ruang: 'Ruang Seminar A', tujuan: 'Seminar kewirausahaan digital'),
    contoh(id: 'b', ruang: 'Lab Komputer 2', tujuan: 'Praktikum basis data', status: 'Disetujui'),
    contoh(id: 'c', ruang: 'Ruang Rapat 3', tujuan: 'Rapat panitia tahunan', status: 'Ditolak'),
  ];

  void ukuranPonsel(WidgetTester tester) {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
  }

  void ukuranLaptop(WidgetTester tester) {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
  }

  Future<void> bukaReservasiSaya(WidgetTester tester) async {
    await tester.tap(find.text('Reservasi Saya').last);
    await tester.pumpAndSettle();
  }

  group('Logika pencarian dan filter', () {
    test('kata kunci mencocokkan nama ruang, tujuan, dan tanggal', () {
      expect(saringReservasi(dataUji, kataKunci: 'seminar').single.namaRuang,
          'Ruang Seminar A');
      expect(saringReservasi(dataUji, kataKunci: 'PRAKTIKUM').single.namaRuang,
          'Lab Komputer 2');
      expect(saringReservasi(dataUji, kataKunci: '16/11').length, 3);
      expect(saringReservasi(dataUji, kataKunci: '  seminar  ').length, 1);
    });

    test('filter status dan kombinasi dengan kata kunci', () {
      expect(saringReservasi(dataUji, status: 'Disetujui').single.namaRuang,
          'Lab Komputer 2');
      expect(saringReservasi(dataUji, status: 'Menunggu').length, 1);
      expect(
        saringReservasi(dataUji, kataKunci: 'rapat', status: 'Menunggu'),
        isEmpty,
      );
      expect(
        saringReservasi(dataUji, kataKunci: 'rapat', status: 'Ditolak').length,
        1,
      );
    });

    test('hitungStatus menghitung per status dan total', () {
      final jumlah = hitungStatus(dataUji);
      expect(jumlah['Menunggu'], 1);
      expect(jumlah['Disetujui'], 1);
      expect(jumlah['Ditolak'], 1);
      expect(jumlah['total'], 3);
      expect(hitungStatus(const [])['total'], 0);
    });

    test('filterAktif hanya benar bila ada kata kunci atau status dipilih', () {
      expect(filterAktif(), isFalse);
      expect(filterAktif(kataKunci: '  '), isFalse);
      expect(filterAktif(kataKunci: 'a'), isTrue);
      expect(filterAktif(status: 'Menunggu'), isTrue);
    });
  });

  group('Antarmuka pencarian dan filter', () {
    testWidgets('pencarian menyaring daftar reservasi', (tester) async {
      ukuranPonsel(tester);
      final layanan = LayananMemori(reservasiAwal: dataUji);
      await tester.pumpWidget(
        RoomBookApp(halamanAwal: HalamanUtama(layanan: layanan)),
      );
      await tester.pumpAndSettle();
      await bukaReservasiSaya(tester);

      // Dua kartu pertama tampil; kartu ketiga berada di luar layar.
      expect(find.text('Ruang Seminar A'), findsOneWidget);
      expect(find.text('Lab Komputer 2'), findsOneWidget);

      await tester.drag(find.byType(ListView), const Offset(0, -240));
      await tester.pumpAndSettle();
      expect(find.text('Ruang Rapat 3'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'seminar');
      await tester.pumpAndSettle();

      expect(find.text('Ruang Seminar A'), findsOneWidget);
      expect(find.text('Lab Komputer 2'), findsNothing);
      expect(find.text('Ruang Rapat 3'), findsNothing);
    });

    testWidgets('filter status memakai chip dan menampilkan jumlah',
        (tester) async {
      ukuranPonsel(tester);
      final layanan = LayananMemori(reservasiAwal: dataUji);
      await tester.pumpWidget(
        RoomBookApp(halamanAwal: HalamanUtama(layanan: layanan)),
      );
      await tester.pumpAndSettle();
      await bukaReservasiSaya(tester);

      expect(find.text('Semua (3)'), findsOneWidget);
      expect(find.text('Disetujui (1)'), findsOneWidget);

      await tester.tap(find.text('Disetujui (1)'));
      await tester.pumpAndSettle();

      expect(find.text('Lab Komputer 2'), findsOneWidget);
      expect(find.text('Ruang Seminar A'), findsNothing);
    });

    testWidgets('hasil kosong memberi pesan yang berbeda dari data kosong',
        (tester) async {
      ukuranPonsel(tester);
      final layanan = LayananMemori(reservasiAwal: dataUji);
      await tester.pumpWidget(
        RoomBookApp(halamanAwal: HalamanUtama(layanan: layanan)),
      );
      await tester.pumpAndSettle();
      await bukaReservasiSaya(tester);

      await tester.enterText(find.byType(TextField), 'tidak-ada-yang-cocok');
      await tester.pumpAndSettle();

      expect(find.textContaining('Tidak ada reservasi yang cocok'), findsOneWidget);
      expect(find.textContaining('Belum ada reservasi'), findsNothing);
    });

    testWidgets('ringkasan dashboard menghitung status di Beranda',
        (tester) async {
      ukuranPonsel(tester);
      final layanan = LayananMemori(reservasiAwal: dataUji);
      await tester.pumpWidget(
        RoomBookApp(halamanAwal: HalamanUtama(layanan: layanan)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Menunggu'), findsOneWidget);
      expect(find.text('Disetujui'), findsOneWidget);
      expect(find.text('Ditolak'), findsOneWidget);
      expect(find.text('Total 3 reservasi'), findsOneWidget);
    });
  });

  group('Tampilan responsif', () {
    testWidgets('lebar ≥860 px memakai grid dua kolom', (tester) async {
      ukuranLaptop(tester);
      final layanan = LayananMemori(reservasiAwal: dataUji);
      await tester.pumpWidget(
        RoomBookApp(halamanAwal: HalamanUtama(layanan: layanan)),
      );
      await tester.pumpAndSettle();
      await bukaReservasiSaya(tester);

      final grid = tester.widget<GridView>(find.byType(GridView));
      final delegate =
          grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
      expect(delegate.crossAxisCount, 2);
      expect(delegate.mainAxisExtent, 140);
    });

    testWidgets('ponsel tetap memakai daftar satu kolom', (tester) async {
      ukuranPonsel(tester);
      final layanan = LayananMemori(reservasiAwal: dataUji);
      await tester.pumpWidget(
        RoomBookApp(halamanAwal: HalamanUtama(layanan: layanan)),
      );
      await tester.pumpAndSettle();
      await bukaReservasiSaya(tester);

      expect(find.byType(GridView), findsNothing);
      expect(find.byType(ListView), findsWidgets);
    });
  });
}
