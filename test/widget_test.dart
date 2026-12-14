import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:roombook/data/data_simulasi.dart';
import 'package:roombook/main.dart';
import 'package:roombook/pages/halaman_utama.dart';
import 'package:roombook/services/layanan_firestore.dart';

void main() {
  // Ukuran layar ponsel agar NavigationBar yang dipakai.
  void ukuranPonsel(WidgetTester tester) {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
  }

  testWidgets('Tiga tujuan utama dan tampilan data awal dari stream',
      (tester) async {
    ukuranPonsel(tester);
    final layanan = LayananMemori();
    await tester.pumpWidget(
      RoomBookApp(halamanAwal: HalamanUtama(layanan: layanan)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Halo, Rani Mahasiswa'), findsOneWidget);

    await tester.tap(find.text('Ruang'));
    await tester.pumpAndSettle();
    expect(find.text('Daftar Ruang'), findsOneWidget);
    expect(find.text('Ruang Seminar A'), findsOneWidget);

    await tester.tap(find.text('Reservasi Saya').last);
    await tester.pumpAndSettle();
    expect(find.text('Lab Komputer 2'), findsOneWidget);
  });

  testWidgets('Form: validasi menolak isian kosong dan nilai di luar batas',
      (tester) async {
    ukuranPonsel(tester);
    final layanan = LayananMemori();
    await tester.pumpWidget(
      RoomBookApp(halamanAwal: HalamanUtama(layanan: layanan)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, 'Ajukan Reservasi'));
    await tester.pumpAndSettle();

    // Kirim tanpa isian
    await tester.tap(find.widgetWithText(FilledButton, 'Kirim'));
    await tester.pumpAndSettle();
    expect(find.text('Pilih ruang'), findsOneWidget);
    expect(find.text('Tanggal wajib diisi'), findsOneWidget);
    expect(find.text('Pilih jam'), findsOneWidget);
    expect(find.text('Jumlah peserta wajib diisi'), findsOneWidget);
    expect(find.text('Tujuan kegiatan wajib diisi'), findsOneWidget);
    expect(
      find.text('Periksa kembali isian yang ditandai merah'),
      findsOneWidget,
    );

    // Nol peserta dan tujuan terlalu pendek
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Jumlah peserta'),
      '0',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Tujuan kegiatan'),
      'Rapat',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Kirim'));
    await tester.pumpAndSettle();
    expect(find.text('Jumlah peserta tidak boleh nol'), findsOneWidget);
    expect(find.text('Minimal 10 karakter'), findsOneWidget);
  });

  testWidgets('Form: isian valid tersimpan dan tampil di Reservasi Saya',
      (tester) async {
    ukuranPonsel(tester);
    final layanan = LayananMemori();
    final jumlahAwal = layanan.daftarReservasiSaatIni.length;
    await tester.pumpWidget(
      RoomBookApp(halamanAwal: HalamanUtama(layanan: layanan)),
    );
    await tester.pumpAndSettle();

    // Buka form dari Daftar Ruang agar ruang sudah terpilih
    await tester.tap(find.text('Ruang'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ruang Rapat 3'));
    await tester.pumpAndSettle();

    // Melebihi kapasitas (12)
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Jumlah peserta'),
      '15',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Kirim'));
    await tester.pumpAndSettle();
    expect(find.text('Melebihi kapasitas ruang (12)'), findsOneWidget);

    // Tanggal lewat date picker
    await tester.tap(find.widgetWithText(TextFormField, 'Tanggal'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    // Jam lewat dropdown
    await tester.tap(find.widgetWithText(DropdownButtonFormField<String>, 'Jam'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('13.00–15.00').last);
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Jumlah peserta'),
      '10',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Tujuan kegiatan'),
      'Rapat koordinasi BEM',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Kirim'));
    await tester.pumpAndSettle();

    expect(layanan.daftarReservasiSaatIni.length, jumlahAwal + 1);
    expect(
      find.text('Reservasi tersimpan ke Firestore. Status: Menunggu'),
      findsOneWidget,
    );

    await tester.tap(find.text('Reservasi Saya').last);
    await tester.pumpAndSettle();
    expect(find.text('Ruang Rapat 3'), findsOneWidget);
  });

  testWidgets('Form: menolak jadwal yang bentrok pada ruang, tanggal, jam sama',
      (tester) async {
    ukuranPonsel(tester);
    final hariIni = DateTime.now();
    final tgl =
        '${hariIni.day.toString().padLeft(2, '0')}/${hariIni.month.toString().padLeft(2, '0')}/${hariIni.year}';
    final layanan = LayananMemori(
      reservasiAwal: [
        Reservasi(
          idReservasi: 'res-bentrok',
          idPengguna: 'uid-lain',
          idRuang: 'ruang-rapat-3',
          namaRuang: 'Ruang Rapat 3',
          tanggal: tgl,
          jamMulai: '13.00',
          jamSelesai: '15.00',
          peserta: 8,
          tujuan: 'Rapat panitia tahunan',
          status: 'Menunggu',
          dibuatPada: DateTime(2026, 11, 14, 8, 0),
        ),
      ],
    );

    await tester.pumpWidget(
      RoomBookApp(halamanAwal: HalamanUtama(layanan: layanan)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Ruang'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ruang Rapat 3'));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(TextFormField, 'Tanggal'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(DropdownButtonFormField<String>, 'Jam'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('13.00–15.00').last);
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Jumlah peserta'),
      '10',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Tujuan kegiatan'),
      'Rapat koordinasi kedua',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Kirim'));
    await tester.pumpAndSettle();

    expect(
      find.text('Ruang Rapat 3 sudah dipesan pada $tgl pukul 13.00–15.00.'),
      findsOneWidget,
    );
    expect(layanan.daftarReservasiSaatIni.length, 1);
  });

  test('Model ERD: pemetaan toMap, fromMap, dan pecahJam sesuai field Firestore',
      () {
    final (mulai, selesai) = pecahJam('10.00–12.00');
    expect(mulai, '10.00');
    expect(selesai, '12.00');

    final waktu = DateTime(2026, 11, 14, 10, 0);
    final pengguna = Pengguna(
      idPengguna: 'u1',
      namaLengkap: 'Budi Santoso',
      email: 'budi@unisbank.ac.id',
      nomorTelepon: '0812345',
      peran: 'mahasiswa',
      dibuatPada: waktu,
    );
    final penggunaBaca = Pengguna.fromMap('u1', pengguna.toMap());
    expect(penggunaBaca.namaLengkap, 'Budi Santoso');
    expect(penggunaBaca.peran, 'mahasiswa');

    final ruang = daftarRuangAwal.first;
    final ruangBaca = Ruang.fromMap(ruang.idRuang, ruang.toMap());
    expect(ruangBaca.lokasiGedung, 'Gedung Utama');
    expect(ruangBaca.kapasitas, 40);

    final res = Reservasi(
      idReservasi: 'r1',
      idPengguna: 'u1',
      idRuang: ruang.idRuang,
      namaRuang: ruang.namaRuang,
      tanggal: '16/11/2026',
      jamMulai: mulai,
      jamSelesai: selesai,
      peserta: 25,
      tujuan: 'Seminar kewirausahaan digital',
      dibuatPada: waktu,
    );
    final resBaca = Reservasi.fromMap('r1', res.toMap());
    expect(resBaca.namaRuang, 'Ruang Seminar A');
    expect(resBaca.jam, '10.00–12.00');
    expect(resBaca.peserta, 25);
  });
}
