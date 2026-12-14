import 'package:flutter/material.dart';

import '../data/data_simulasi.dart';
import '../services/layanan_firestore.dart';
import '../utils/filter_reservasi.dart';
import '../widgets/lebar_konten.dart';
import 'form_reservasi_page.dart';

/// Beranda: titik masuk alur bisnis inti sekaligus **ringkasan dashboard**
/// (Minggu 13).
///
/// Seluruh ringkasan memakai **satu langganan stream** reservasi, bukan
/// beberapa StreamBuilder terpisah untuk data yang sama. Sejak Minggu 14
/// (perbaikan BUG-03), keadaan galat koneksi menyediakan tombol **Coba Lagi**.
class BerandaPage extends StatefulWidget {
  const BerandaPage({super.key, required this.layanan, this.onBukaRiwayat});

  final LayananRoomBook layanan;
  final VoidCallback? onBukaRiwayat;

  @override
  State<BerandaPage> createState() => _BerandaPageState();
}

class _BerandaPageState extends State<BerandaPage> {
  int _percobaan = 0;

  void _cobaLagi() => setState(() => _percobaan++);

  Future<void> _bukaForm(BuildContext context) async {
    final tersimpan = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => FormReservasiPage(layanan: widget.layanan),
      ),
    );
    if (tersimpan == true) {
      widget.onBukaRiwayat?.call();
    }
  }

  String _panduan(List<Reservasi> daftar) {
    if (daftar.isEmpty) {
      return 'Langkah 1 — pilih ruang, lalu isi form reservasi.';
    }
    final menunggu = daftar.where((r) => r.bisaDiubah).length;
    if (menunggu > 0) {
      return 'Langkah 4 — pantau status di Reservasi Saya; ubah atau batalkan bila perlu.';
    }
    return 'Semua reservasi sudah diputuskan pengelola. Tidak ada aksi tersisa.';
  }

  Widget _ringkasan(List<Reservasi> daftar) {
    final jumlah = hitungStatus(daftar);
    Widget kartu(String label, int nilai, Color warna) {
      return Expanded(
        child: Card(
          margin: const EdgeInsets.symmetric(horizontal: 4),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
            child: Column(
              children: [
                Text(
                  '$nilai',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: warna,
                  ),
                ),
                const SizedBox(height: 2),
                Text(label, style: const TextStyle(fontSize: 12)),
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            kartu('Menunggu', jumlah['Menunggu'] ?? 0, const Color(0xFF7A1C2E)),
            kartu('Disetujui', jumlah['Disetujui'] ?? 0, const Color(0xFF15803D)),
            kartu('Ditolak', jumlah['Ditolak'] ?? 0, const Color(0xFFB91C1C)),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(left: 4, top: 2),
          child: Text(
            'Total ${jumlah['total'] ?? 0} reservasi',
            style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final teks = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Beranda'),
        actions: [
          IconButton(
            tooltip: 'Keluar',
            icon: const Icon(Icons.logout),
            onPressed: () => widget.layanan.keluar(),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: LebarKonten(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  StreamBuilder<Pengguna?>(
                    key: ValueKey('user-$_percobaan'),
                    stream: widget.layanan.streamPenggunaAktif(),
                    builder: (context, snapUser) {
                      final nama = snapUser.data?.namaLengkap ?? '';
                      final sapaan =
                          nama.isNotEmpty ? 'Halo, $nama' : 'Halo, selamat datang';
                      return Text(sapaan, style: teks.titleLarge);
                    },
                  ),
                  const SizedBox(height: 16),
                  StreamBuilder<List<Reservasi>>(
                    key: ValueKey('res-$_percobaan'),
                    stream: widget.layanan.streamReservasiSaya(),
                    builder: (context, snapRes) {
                      if (snapRes.hasError) {
                        return Card(
                          child: ListTile(
                            leading: const Icon(Icons.cloud_off),
                            title: const Text('Ringkasan reservasi'),
                            subtitle: const Text(
                              'Gagal memuat data dari Firestore. Periksa koneksi.',
                            ),
                            trailing: TextButton(
                              onPressed: _cobaLagi,
                              child: const Text('Coba Lagi'),
                            ),
                          ),
                        );
                      }
                      final daftar = snapRes.data ?? const <Reservasi>[];
                      final adaMenunggu = daftar.any((r) => r.bisaDiubah);
                      final isiTerakhir = daftar.isEmpty
                          ? 'Belum ada reservasi'
                          : '${daftar.first.namaRuang} · ${daftar.first.tanggal} · ${daftar.first.status}';

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Card(
                            color: const Color(0xFFF8EBED),
                            child: ListTile(
                              leading: Icon(
                                adaMenunggu ? Icons.edit_calendar : Icons.route,
                                color: const Color(0xFF7A1C2E),
                              ),
                              title: const Text('Langkah berikutnya'),
                              subtitle: Text(_panduan(daftar)),
                            ),
                          ),
                          const SizedBox(height: 8),
                          _ringkasan(daftar),
                          const SizedBox(height: 8),
                          Card(
                            child: ListTile(
                              title: const Text('Reservasi terakhir'),
                              subtitle: Text(isiTerakhir),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 24),
                  Text('Ruang tersedia hari ini', style: teks.titleMedium),
                  const SizedBox(height: 8),
                  StreamBuilder<List<Ruang>>(
                    key: ValueKey('ruang-$_percobaan'),
                    stream: widget.layanan.streamDaftarRuang(),
                    builder: (context, snapRuang) {
                      if (snapRuang.connectionState == ConnectionState.waiting &&
                          !snapRuang.hasData) {
                        return const Padding(
                          padding: EdgeInsets.all(16),
                          child: Center(child: CircularProgressIndicator()),
                        );
                      }
                      if (snapRuang.hasError) {
                        return Card(
                          child: ListTile(
                            leading: const Icon(Icons.cloud_off),
                            title: const Text('Gagal memuat daftar ruang.'),
                            trailing: TextButton(
                              onPressed: _cobaLagi,
                              child: const Text('Coba Lagi'),
                            ),
                          ),
                        );
                      }
                      final daftar = snapRuang.data ?? const <Ruang>[];
                      if (daftar.isEmpty) {
                        return const Text('Belum ada data ruang di Firestore.');
                      }
                      return Column(
                        children: [
                          for (final ruang in daftar.take(2))
                            Card(
                              child: ListTile(
                                leading: const Icon(Icons.meeting_room),
                                title: Text(ruang.namaRuang),
                                subtitle: Text(
                                  '${ruang.lokasiGedung} · Kapasitas ${ruang.kapasitas}',
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => _bukaForm(context),
                child: const Text('Ajukan Reservasi'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
