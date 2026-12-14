import 'package:flutter/material.dart';

import '../../data/data_simulasi.dart';
import '../../services/layanan_firestore.dart';
import '../../utils/filter_reservasi.dart';
import '../../widgets/keadaan_kosong.dart';
import '../../widgets/lebar_konten.dart';

/// Halaman Antrean Persetujuan khusus peran **Pengelola (Admin)**.
///
/// Menampilkan seluruh reservasi lintas pengguna, filter status (bawaan:
/// `Menunggu`), pencarian (termasuk nama pemohon), serta aksi **Setujui**
/// (cek bentrok otomatis) dan **Tolak** (wajib isi alasan penolakan).
class PersetujuanPage extends StatefulWidget {
  const PersetujuanPage({super.key, required this.layanan});

  final LayananRoomBook layanan;

  @override
  State<PersetujuanPage> createState() => _PersetujuanPageState();
}

class _PersetujuanPageState extends State<PersetujuanPage> {
  final _cariController = TextEditingController();
  String _kataKunci = '';
  String _status = 'Menunggu';
  int _percobaan = 0;

  @override
  void dispose() {
    _cariController.dispose();
    super.dispose();
  }

  void _cobaLagi() => setState(() => _percobaan++);

  void _resetFilter() {
    _cariController.clear();
    setState(() {
      _kataKunci = '';
      _status = statusSemua;
    });
  }

  Future<void> _setujui(Reservasi r) async {
    String catatan = '';
    final yakin = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Setujui reservasi?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${r.namaRuang}\n${r.tanggal} · ${r.jam} (${r.peserta} orang)\n'
              'Pemohon: ${r.namaPemohon.isNotEmpty ? r.namaPemohon : '-'}',
            ),
            const SizedBox(height: 12),
            TextField(
              onChanged: (v) => catatan = v,
              decoration: const InputDecoration(
                labelText: 'Catatan pengelola (opsional)',
                hintText: 'Mis. Kunci diambil di tata usaha',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Setujui'),
          ),
        ],
      ),
    );
    if (yakin != true || !mounted) return;

    await _simpanKeputusan(
      idReservasi: r.idReservasi,
      statusBaru: 'Disetujui',
      catatan: catatan.trim(),
    );
  }

  Future<void> _tolak(Reservasi r) async {
    final formKey = GlobalKey<FormState>();
    String alasan = '';
    final yakin = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tolak reservasi?'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${r.namaRuang} · ${r.tanggal} · ${r.jam}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              TextFormField(
                onChanged: (v) => alasan = v,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Alasan penolakan (wajib)',
                  hintText: 'Mis. Ruang dipakai ujian fakultas',
                  border: OutlineInputBorder(),
                ),
                validator: (v) {
                  if (v == null || v.trim().length < 5) {
                    return 'Minimal 5 karakter';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFB91C1C),
            ),
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(ctx, true);
              }
            },
            child: const Text('Tolak'),
          ),
        ],
      ),
    );
    if (yakin != true || !mounted) return;

    await _simpanKeputusan(
      idReservasi: r.idReservasi,
      statusBaru: 'Ditolak',
      catatan: alasan.trim(),
    );
  }

  Future<void> _simpanKeputusan({
    required String idReservasi,
    required String statusBaru,
    required String catatan,
  }) async {
    final pesan = ScaffoldMessenger.of(context);
    pesan.hideCurrentSnackBar();
    try {
      await widget.layanan.putuskanReservasi(
        idReservasi: idReservasi,
        statusBaru: statusBaru,
        catatanAdmin: catatan,
      );
      pesan.showSnackBar(
        SnackBar(content: Text('Reservasi berhasil diubah menjadi $statusBaru.')),
      );
    } on JadwalBentrokException catch (e) {
      pesan.showSnackBar(SnackBar(content: Text(e.pesan)));
    } on OperasiDitolakException catch (e) {
      pesan.showSnackBar(SnackBar(content: Text(e.pesan)));
    } catch (_) {
      pesan.showSnackBar(
        const SnackBar(
          content: Text('Gagal menyimpan keputusan. Periksa koneksi & Rules.'),
        ),
      );
    }
  }

  Color _warnaStatus(String status) {
    switch (status.toLowerCase()) {
      case 'disetujui':
        return const Color(0xFF15803D);
      case 'ditolak':
        return const Color(0xFFB91C1C);
      default:
        return const Color(0xFF7A1C2E);
    }
  }

  Widget _kartu(Reservasi r) {
    final warna = _warnaStatus(r.status);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    r.namaRuang,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Chip(
                  label: Text(
                    r.status,
                    style: TextStyle(color: warna, fontWeight: FontWeight.w600),
                  ),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Pemohon: ${r.namaPemohon.isNotEmpty ? r.namaPemohon : r.idPengguna}',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
            ),
            Text(
              '${r.tanggal} · ${r.jam} · ${r.peserta} orang',
              style: const TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 2),
            Text(
              r.tujuan,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, color: Color(0xFF475569)),
            ),
            if (r.catatanAdmin.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                'Catatan: ${r.catatanAdmin}'
                '${r.diputuskanOleh.isNotEmpty ? ' (${r.diputuskanOleh})' : ''}',
                style: TextStyle(fontSize: 12, color: warna),
              ),
            ],
            if (r.bisaDiubah) ...[
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _tolak(r),
                    icon: const Icon(Icons.close, size: 18),
                    label: const Text('Tolak'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: () => _setujui(r),
                    icon: const Icon(Icons.check, size: 18),
                    label: const Text('Setujui'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _bilahCari(List<Reservasi> semua) {
    final jumlah = hitungStatus(semua);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _cariController,
          onChanged: (v) => setState(() => _kataKunci = v),
          decoration: InputDecoration(
            hintText: 'Cari pemohon, ruang, tujuan, atau tanggal',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _kataKunci.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Hapus pencarian',
                    icon: const Icon(Icons.clear),
                    onPressed: () {
                      _cariController.clear();
                      setState(() => _kataKunci = '');
                    },
                  ),
            border: const OutlineInputBorder(),
            isDense: true,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final s in statusTersedia)
              FilterChip(
                label: Text(
                  s == statusSemua
                      ? 'Semua (${jumlah['total'] ?? 0})'
                      : '$s (${jumlah[s] ?? 0})',
                ),
                selected: _status == s,
                onSelected: (_) => setState(() => _status = s),
              ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Persetujuan Reservasi')),
      body: StreamBuilder<List<Reservasi>>(
        key: ValueKey(_percobaan),
        stream: widget.layanan.streamSemuaReservasi(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return KeadaanKosong(
              ikon: Icons.cloud_off,
              pesan:
                  'Gagal memuat antrean persetujuan.\nPeriksa koneksi atau Security Rules.',
              labelAksi: 'Coba Lagi',
              onAksi: _cobaLagi,
            );
          }

          final semua = snapshot.data ?? const <Reservasi>[];
          final hasil = saringReservasi(
            semua,
            kataKunci: _kataKunci,
            status: _status,
          );
          final aktif = filterAktif(kataKunci: _kataKunci, status: _status);

          return LebarKonten(
            lebarMaks: 1040,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: _bilahCari(semua),
                ),
                Expanded(
                  child: semua.isEmpty
                      ? const KeadaanKosong(
                          ikon: Icons.inbox_outlined,
                          pesan: 'Belum ada pengajuan reservasi dari pemohon.',
                        )
                      : hasil.isEmpty
                          ? KeadaanKosong(
                              ikon: Icons.check_circle_outline,
                              pesan: _status == 'Menunggu' && _kataKunci.isEmpty
                                  ? 'Semua pengajuan sudah diputuskan.'
                                  : 'Tidak ada reservasi yang cocok.',
                              labelAksi: aktif ? 'Reset Filter' : null,
                              onAksi: aktif ? _resetFilter : null,
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.all(16),
                              itemCount: hasil.length,
                              itemBuilder: (context, i) => _kartu(hasil[i]),
                            ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
