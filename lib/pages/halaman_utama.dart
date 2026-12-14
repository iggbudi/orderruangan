import 'package:flutter/material.dart';

import '../services/layanan_firestore.dart';
import 'beranda_page.dart';
import 'daftar_ruang_page.dart';
import 'reservasi_saya_page.dart';

/// Wadah tiga tujuan utama (rancangan navigasi Minggu 3) sekaligus pemilik
/// keadaan "tab aktif".
///
/// Sejak Minggu 12, halaman anak tidak berpindah tab sendiri. Setelah alur
/// reservasi selesai, Beranda/DaftarRuang memanggil [onBukaRiwayat] sehingga
/// pengguna langsung dibawa ke daftar riwayat — satu alur tanpa jalan buntu.
class HalamanUtama extends StatefulWidget {
  const HalamanUtama({super.key, this.layanan});

  final LayananRoomBook? layanan;

  @override
  State<HalamanUtama> createState() => _HalamanUtamaState();
}

class _HalamanUtamaState extends State<HalamanUtama> {
  int _indeks = 0;
  late final LayananRoomBook _layanan = widget.layanan ?? LayananFirestore();

  @override
  void initState() {
    super.initState();
    // Pastikan collection `rooms` terisi data awal saat aplikasi dibuka pertama kali.
    // Perbaikan BUG-02 (Minggu 14): tangkap galat agar tidak memicu unhandled
    // async exception ketika aplikasi dibuka dalam kondisi offline.
    _layanan.isiRuangAwalJikaKosong().catchError((_) {});
  }

  void _pilih(int indeks) {
    setState(() {
      _indeks = indeks;
    });
  }

  /// Dipanggil halaman anak setelah reservasi tersimpan: pindah ke tab riwayat.
  void _bukaRiwayat() => setState(() => _indeks = 2);

  /// Mempertahankan tiga tab tetap terpasang dengan IndexedStack agar
  /// langganan Firestore tidak dibuka ulang setiap kali berpindah tab.
  Widget _isiTab() {
    return IndexedStack(
      index: _indeks,
      children: [
        BerandaPage(
          layanan: _layanan,
          onBukaRiwayat: _bukaRiwayat,
        ),
        DaftarRuangPage(
          layanan: _layanan,
          onBukaRiwayat: _bukaRiwayat,
        ),
        ReservasiSayaPage(layanan: _layanan),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool layarLebar = MediaQuery.sizeOf(context).width >= 600;

    if (layarLebar) {
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: _indeks,
              onDestinationSelected: _pilih,
              labelType: NavigationRailLabelType.all,
              destinations: const [
                NavigationRailDestination(
                  icon: Icon(Icons.home_outlined),
                  selectedIcon: Icon(Icons.home),
                  label: Text('Beranda'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.meeting_room_outlined),
                  selectedIcon: Icon(Icons.meeting_room),
                  label: Text('Ruang'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.event_note_outlined),
                  selectedIcon: Icon(Icons.event_note),
                  label: Text('Reservasi Saya'),
                ),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(child: _isiTab()),
          ],
        ),
      );
    }

    return Scaffold(
      body: _isiTab(),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _indeks,
        onDestinationSelected: _pilih,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Beranda',
          ),
          NavigationDestination(
            icon: Icon(Icons.meeting_room_outlined),
            selectedIcon: Icon(Icons.meeting_room),
            label: 'Ruang',
          ),
          NavigationDestination(
            icon: Icon(Icons.event_note_outlined),
            selectedIcon: Icon(Icons.event_note),
            label: 'Reservasi Saya',
          ),
        ],
      ),
    );
  }
}
