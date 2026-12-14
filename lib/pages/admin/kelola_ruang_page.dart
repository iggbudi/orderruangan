import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/data_simulasi.dart';
import '../../services/layanan_firestore.dart';
import '../../widgets/keadaan_kosong.dart';
import '../../widgets/lebar_konten.dart';

/// Halaman Kelola Master Ruang khusus peran **Pengelola (Admin)**.
///
/// Mendukung tambah ruang baru, ubah detail ruang, serta sakelar cepat status
/// `tersedia` <-> `perbaikan` (sesuai ERD `RUANG`).
class KelolaRuangPage extends StatefulWidget {
  const KelolaRuangPage({super.key, required this.layanan});

  final LayananRoomBook layanan;

  @override
  State<KelolaRuangPage> createState() => _KelolaRuangPageState();
}

class _KelolaRuangPageState extends State<KelolaRuangPage> {
  int _percobaan = 0;

  void _cobaLagi() => setState(() => _percobaan++);

  Future<void> _ubahStatus(Ruang ruang, bool tersedia) async {
    final statusBaru = tersedia ? 'tersedia' : 'perbaikan';
    final pesan = ScaffoldMessenger.of(context);
    pesan.hideCurrentSnackBar();
    try {
      await widget.layanan.ubahStatusRuang(
        idRuang: ruang.idRuang,
        statusBaru: statusBaru,
      );
      pesan.showSnackBar(
        SnackBar(
          content: Text('${ruang.namaRuang} diubah menjadi "$statusBaru".'),
        ),
      );
    } on OperasiDitolakException catch (e) {
      pesan.showSnackBar(SnackBar(content: Text(e.pesan)));
    } catch (_) {
      pesan.showSnackBar(
        const SnackBar(
          content: Text('Gagal mengubah status ruang. Periksa koneksi & Rules.'),
        ),
      );
    }
  }

  Future<void> _bukaFormRuang({Ruang? awal}) async {
    final formKey = GlobalKey<FormState>();
    String nama = awal?.namaRuang ?? '';
    String gedung = awal?.lokasiGedung ?? '';
    String lantai = awal != null ? awal.lantai.toString() : '1';
    String kapasitas = awal != null ? awal.kapasitas.toString() : '20';
    String fasilitas = awal != null ? awal.fasilitas.join(', ') : 'Proyektor, AC';

    final simpan = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(awal == null ? 'Tambah Ruang Baru' : 'Ubah Data Ruang'),
        content: SingleChildScrollView(
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  initialValue: nama,
                  onChanged: (v) => nama = v,
                  decoration: const InputDecoration(
                    labelText: 'Nama ruang',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  initialValue: gedung,
                  onChanged: (v) => gedung = v,
                  decoration: const InputDecoration(
                    labelText: 'Lokasi gedung',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        initialValue: lantai,
                        onChanged: (v) => lantai = v,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        decoration: const InputDecoration(
                          labelText: 'Lantai',
                          border: OutlineInputBorder(),
                        ),
                        validator: (v) =>
                            (int.tryParse(v ?? '') ?? 0) <= 0 ? '> 0' : null,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        initialValue: kapasitas,
                        onChanged: (v) => kapasitas = v,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        decoration: const InputDecoration(
                          labelText: 'Kapasitas',
                          border: OutlineInputBorder(),
                        ),
                        validator: (v) =>
                            (int.tryParse(v ?? '') ?? 0) <= 0 ? '> 0' : null,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextFormField(
                  initialValue: fasilitas,
                  onChanged: (v) => fasilitas = v,
                  decoration: const InputDecoration(
                    labelText: 'Fasilitas (pisahkan koma)',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(ctx, true);
              }
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );

    if (simpan != true || !mounted) return;
    final ruangBaru = Ruang(
      idRuang: awal?.idRuang ?? '',
      namaRuang: nama.trim(),
      lokasiGedung: gedung.trim(),
      lantai: int.parse(lantai),
      kapasitas: int.parse(kapasitas),
      fasilitas: fasilitas
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList(),
      status: awal?.status ?? 'tersedia',
    );
    final pesan = ScaffoldMessenger.of(context);
    pesan.hideCurrentSnackBar();
    try {
      await widget.layanan.simpanRuang(ruangBaru);
      pesan.showSnackBar(
        SnackBar(content: Text('Ruang "${ruangBaru.namaRuang}" tersimpan.')),
      );
    } on OperasiDitolakException catch (e) {
      pesan.showSnackBar(SnackBar(content: Text(e.pesan)));
    } catch (_) {
      pesan.showSnackBar(
        const SnackBar(
          content: Text('Gagal menyimpan ruang. Periksa koneksi & Rules.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kelola Ruang'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              onPressed: () => _bukaFormRuang(),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Tambah Ruang'),
            ),
          ),
        ],
      ),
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
              pesan:
                  'Gagal memuat data ruang.\nPeriksa koneksi atau Security Rules.',
              labelAksi: 'Coba Lagi',
              onAksi: _cobaLagi,
            );
          }

          final daftar = snapshot.data ?? const <Ruang>[];
          if (daftar.isEmpty) {
            return KeadaanKosong(
              ikon: Icons.meeting_room_outlined,
              pesan: 'Belum ada ruang terdaftar.',
              labelAksi: 'Tambah Ruang',
              onAksi: () => _bukaFormRuang(),
            );
          }

          return LebarKonten(
            lebarMaks: 1000,
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: daftar.length,
              itemBuilder: (context, i) {
                final r = daftar[i];
                final tersedia = r.bisaDipesan;
                return Card(
                  child: ListTile(
                    leading: Icon(
                      tersedia ? Icons.meeting_room : Icons.build_circle_outlined,
                      color: tersedia
                          ? const Color(0xFF15803D)
                          : const Color(0xFFB91C1C),
                    ),
                    title: Text(r.namaRuang),
                    subtitle: Text(
                      '${r.lokasiGedung} Lt. ${r.lantai} · Kapasitas ${r.kapasitas} · '
                      'Status: ${tersedia ? 'Tersedia' : 'Perbaikan'}',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Switch(
                          value: tersedia,
                          onChanged: (v) => _ubahStatus(r, v),
                        ),
                        IconButton(
                          tooltip: 'Ubah ruang',
                          icon: const Icon(Icons.edit_outlined),
                          onPressed: () => _bukaFormRuang(awal: r),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
