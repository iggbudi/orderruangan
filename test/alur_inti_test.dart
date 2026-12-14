import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:roombook/data/data_simulasi.dart';
import 'package:roombook/main.dart';
import 'package:roombook/pages/halaman_utama.dart';
import 'package:roombook/services/layanan_firestore.dart';
import 'package:roombook/widgets/lebar_konten.dart';

/// Pengujian alur bisnis inti (Minggu 12):
/// pilih ruang → isi form → simpan → riwayat, serta konsistensi mobile/web.
void main() {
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

  int tabAktif(WidgetTester tester) {
    final bar = tester.widget<NavigationBar>(find.byType(NavigationBar));
    return bar.selectedIndex;
  }

  Future<void> isiFormLengkap(WidgetTester tester, {String peserta = '10'}) async {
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
      peserta,
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Tujuan kegiatan'),
      'Rapat koordinasi alur inti',
    );
  }

  testWidgets('Alur inti: pilih ruang → isi form → simpan → riwayat',
      (tester) async {
    ukuranPonsel(tester);
    final layanan = LayananMemori(reservasiAwal: []);
    await tester.pumpWidget(
      RoomBookApp(halamanAwal: HalamanUtama(layanan: layanan)),
    );
    await tester.pumpAndSettle();

    // Beranda: titik masuk alur.
    expect(find.textContaining('Langkah 1'), findsOneWidget);

    // Langkah 1 — pilih ruang dari tab Ruang.
    await tester.tap(find.text('Ruang'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ruang Rapat 3'));
    await tester.pumpAndSettle();

    // Langkah 2 — form menandai posisi langkah dan ruang sudah terpilih.
    expect(find.text('Langkah 2 dari 3 · Isi jadwal dan tujuan'), findsOneWidget);
    expect(find.text('Ruang Rapat 3 (12)'), findsOneWidget);

    // Langkah 3 — isi dan simpan.
    await isiFormLengkap(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Kirim'));
    await tester.pumpAndSettle();

    // Langkah 4 — pengguna otomatis berada di riwayat, tanpa menekan tab.
    expect(find.text('Reservasi Saya'), findsWidgets);
    expect(tabAktif(tester), 2);
    expect(find.text('Ruang Rapat 3'), findsOneWidget);
    expect(find.textContaining('Rapat koordinasi alur inti'), findsOneWidget);
    expect(layanan.daftarReservasiSaatIni.single.status, 'Menunggu');
  });

  testWidgets('Beranda menampilkan panduan langkah sesuai keadaan data',
      (tester) async {
    ukuranPonsel(tester);
    final layanan = LayananMemori();
    await tester.pumpWidget(
      RoomBookApp(halamanAwal: HalamanUtama(layanan: layanan)),
    );
    await tester.pumpAndSettle();

    // Sudah ada reservasi berstatus Menunggu → arahkan ke langkah pemantauan.
    expect(find.textContaining('Langkah 4'), findsOneWidget);
    expect(find.text('Langkah berikutnya'), findsOneWidget);
  });

  testWidgets('Layar lebar: NavigationRail aktif dan isi dibatasi 900 px',
      (tester) async {
    ukuranLaptop(tester);
    final layanan = LayananMemori();
    await tester.pumpWidget(
      RoomBookApp(halamanAwal: HalamanUtama(layanan: layanan)),
    );
    await tester.pumpAndSettle();

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.byType(LebarKonten), findsWidgets);

    // Isi halaman tidak melebar mengikuti lebar browser.
    final lebarIsi = tester.getSize(find.byType(ListView).first).width;
    expect(lebarIsi, lessThanOrEqualTo(900));
  });

  testWidgets('Alur yang sama berjalan di layar lebar (konsisten)',
      (tester) async {
    ukuranLaptop(tester);
    final layanan = LayananMemori(reservasiAwal: []);
    await tester.pumpWidget(
      RoomBookApp(halamanAwal: HalamanUtama(layanan: layanan)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Ruang'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ruang Seminar A'));
    await tester.pumpAndSettle();
    await isiFormLengkap(tester, peserta: '20');
    await tester.tap(find.widgetWithText(FilledButton, 'Kirim'));
    await tester.pumpAndSettle();

    final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
    expect(rail.selectedIndex, 2);
    expect(find.text('Ruang Seminar A'), findsOneWidget);
  });

  testWidgets('Jalur gagal: bentrok tetap di form dan tab tidak berpindah',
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
    await isiFormLengkap(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Kirim'));
    await tester.pumpAndSettle();

    expect(
      find.text('Ruang Rapat 3 sudah dipesan pada $tgl pukul 13.00–15.00.'),
      findsOneWidget,
    );
    expect(layanan.daftarReservasiSaatIni.length, 1);

    // Kembali dari form: tab tetap di Ruang, bukan berpindah ke riwayat.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(tabAktif(tester), 1);
  });
}
