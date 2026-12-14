import 'package:flutter/material.dart';

import '../data/data_simulasi.dart';
import '../services/layanan_firestore.dart';
import '../widgets/keadaan_kosong.dart';
import '../widgets/lebar_konten.dart';
import 'form_reservasi_page.dart';

/// Menampilkan daftar ruang dari collection `rooms` di Firestore.
///
/// Sejak Minggu 13, daftar memakai **grid dua kolom** pada layar lebar dan
/// daftar satu kolom pada ponsel. Sejak Minggu 14 (perbaikan BUG-03), keadaan
/// galat koneksi dilengkapi tombol **Coba Lagi** yang berlangganan ulang.
class DaftarRuangPage extends StatefulWidget {
  const DaftarRuangPage({super.key, required this.layanan, this.onBukaRiwayat});

  final LayananRoomBook layanan;
  final VoidCallback? onBukaRiwayat;

  @override
  State<DaftarRuangPage> createState() => _DaftarRuangPageState();
}

class _DaftarRuangPageState extends State<DaftarRuangPage> {
  int _percobaan = 0;

  void _cobaLagi() => setState(() => _percobaan++);

  Future<void> _pesan(BuildContext context, Ruang ruang) async {
    final tersimpan = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => FormReservasiPage(
          layanan: widget.layanan,
          idRuangAwal: ruang.idRuang,
        ),
      ),
    );
    if (tersimpan == true) {
      widget.onBukaRiwayat?.call();
    }
  }

  Widget _kartu(BuildContext context, Ruang ruang) {
    final fasilitas =
        ruang.fasilitas.isEmpty ? '' : ' · ${ruang.fasilitas.join(', ')}';
    final tersedia = ruang.bisaDipesan;
    return Card(
      color: tersedia ? null : const Color(0xFFF8FAFC),
      child: ListTile(
        leading: Icon(
          tersedia ? Icons.meeting_room : Icons.build_circle_outlined,
          color: tersedia ? null : const Color(0xFFB91C1C),
        ),
        title: Text(ruang.namaRuang),
        subtitle: Text(
          tersedia
              ? '${ruang.lokasiGedung} Lt. ${ruang.lantai} · Kapasitas ${ruang.kapasitas}$fasilitas'
              : '${ruang.lokasiGedung} Lt. ${ruang.lantai} · Sedang perbaikan (tidak dapat dipesan)',
        ),
        trailing: tersedia
            ? const Icon(Icons.chevron_right)
            : const Chip(
                label: Text('Perbaikan', style: TextStyle(fontSize: 11)),
                visualDensity: VisualDensity.compact,
              ),
        enabled: tersedia,
        onTap: tersedia ? () => _pesan(context, ruang) : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Daftar Ruang')),
      body: StreamBuilder<List<Ruang>>(
        key: ValueKey(_percobaan),
        stream: widget.layanan.streamDaftarRuang(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return KeadaanKosong(
              ikon: Icons.cloud_off,
              pesan: 'Gagal memuat daftar ruang.\nPeriksa koneksi atau Security Rules.',
              labelAksi: 'Coba Lagi',
              onAksi: _cobaLagi,
            );
          }

          final daftar = snapshot.data ?? const <Ruang>[];
          if (daftar.isEmpty) {
            return const KeadaanKosong(
              ikon: Icons.meeting_room_outlined,
              pesan: 'Belum ada ruang tersedia',
            );
          }

          return LebarKonten(
            lebarMaks: 1000,
            child: LayoutBuilder(
              builder: (context, c) {
                if (c.maxWidth >= 860) {
                  return GridView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: daftar.length,
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisExtent: 104,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                    ),
                    itemBuilder: (context, i) => _kartu(context, daftar[i]),
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: daftar.length,
                  itemBuilder: (context, i) => _kartu(context, daftar[i]),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
