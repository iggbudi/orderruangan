import 'package:flutter/material.dart';

import '../data/data_simulasi.dart';
import '../services/layanan_firestore.dart';
import '../utils/filter_reservasi.dart';
import '../widgets/keadaan_kosong.dart';
import '../widgets/lebar_konten.dart';
import 'form_reservasi_page.dart';

/// Aksi yang tersedia pada satu baris reservasi (Minggu 11).
enum AksiReservasi { ubah, hapus }

/// Menampilkan daftar reservasi pengguna dengan **pencarian**, **filter
/// status**, aksi ubah/hapus, dan tata letak yang menyesuaikan lebar layar
/// (Minggu 13).
///
/// Seluruh penyaringan dilakukan di Dart memakai [saringReservasi]: data sudah
/// terbatas milik satu pengguna, sehingga tidak perlu query tambahan ke
/// Firestore dan tidak memicu kebutuhan composite index.
class ReservasiSayaPage extends StatefulWidget {
  const ReservasiSayaPage({super.key, required this.layanan});

  final LayananRoomBook layanan;

  @override
  State<ReservasiSayaPage> createState() => _ReservasiSayaPageState();
}

class _ReservasiSayaPageState extends State<ReservasiSayaPage> {
  final _cariController = TextEditingController();
  String _kataKunci = '';
  String _status = statusSemua;
  int _percobaan = 0;

  void _cobaLagi() => setState(() => _percobaan++);

  void _resetFilter() {
    _cariController.clear();
    setState(() {
      _kataKunci = '';
      _status = statusSemua;
    });
  }

  @override
  void dispose() {
    _cariController.dispose();
    super.dispose();
  }

  Future<void> _bukaUbah(Reservasi reservasi) async {
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => FormReservasiPage(
          layanan: widget.layanan,
          reservasiAwal: reservasi,
        ),
      ),
    );
  }

  Future<void> _konfirmasiHapus(Reservasi reservasi) async {
    final yakin = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus reservasi?'),
        content: Text(
          '${reservasi.namaRuang} pada ${reservasi.tanggal} pukul '
          '${reservasi.jam} akan dihapus permanen.\n\n'
          'Tindakan ini tidak dapat dibatalkan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (yakin != true || !mounted) return;

    final pesan = ScaffoldMessenger.of(context);
    pesan.hideCurrentSnackBar();
    try {
      await widget.layanan.hapusReservasi(reservasi.idReservasi);
      pesan.showSnackBar(const SnackBar(content: Text('Reservasi dihapus.')));
    } on OperasiDitolakException catch (e) {
      pesan.showSnackBar(SnackBar(content: Text(e.pesan)));
    } catch (_) {
      pesan.showSnackBar(
        const SnackBar(content: Text('Gagal menghapus. Periksa koneksi dan Rules.')),
      );
    }
  }

  Widget _kartu(Reservasi r) {
    // Tata letak kartu dibuat ringkas dan bertinggi tetap agar rapi baik pada
    // daftar satu kolom (ponsel) maupun grid dua kolom (browser).
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    r.namaRuang,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Chip(
                  label: Text(r.status, style: const TextStyle(fontSize: 12)),
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                PopupMenuButton<AksiReservasi>(
                  tooltip: 'Aksi reservasi',
                  icon: const Icon(Icons.more_vert),
                  iconSize: 20,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                  onSelected: (aksi) {
                    if (aksi == AksiReservasi.ubah) {
                      _bukaUbah(r);
                    } else {
                      _konfirmasiHapus(r);
                    }
                  },
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      value: AksiReservasi.ubah,
                      enabled: r.bisaDiubah,
                      child: const Text('Ubah'),
                    ),
                    PopupMenuItem(
                      value: AksiReservasi.hapus,
                      enabled: r.bisaDiubah,
                      child: const Text('Hapus'),
                    ),
                  ],
                ),
              ],
            ),
            Text(
              '${r.tanggal} · ${r.jam} · ${r.peserta} orang',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12.5),
            ),
            Text(
              r.tujuan,
              maxLines: r.catatanAdmin.isNotEmpty ? 1 : 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12.5, color: Color(0xFF475569)),
            ),
            if (r.catatanAdmin.isNotEmpty)
              Text(
                'Catatan pengelola: ${r.catatanAdmin}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: r.status.toLowerCase() == 'ditolak'
                      ? const Color(0xFFB91C1C)
                      : const Color(0xFF15803D),
                ),
              )
            else if (r.diubahPada != null)
              const Text(
                '(pernah diubah)',
                style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
              ),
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
            hintText: 'Cari nama ruang, tujuan, atau tanggal',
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
      appBar: AppBar(title: const Text('Reservasi Saya')),
      body: StreamBuilder<List<Reservasi>>(
        key: ValueKey(_percobaan),
        stream: widget.layanan.streamReservasiSaya(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return KeadaanKosong(
              ikon: Icons.cloud_off,
              pesan:
                  'Gagal memuat reservasi.\nPeriksa koneksi atau Security Rules.',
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
            lebarMaks: 1000,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: _bilahCari(semua),
                ),
                Expanded(
                  child: semua.isEmpty
                      ? const KeadaanKosong(
                          ikon: Icons.event_note_outlined,
                          pesan:
                              'Belum ada reservasi.\nAjukan reservasi pertama Anda.',
                        )
                      : hasil.isEmpty
                          ? KeadaanKosong(
                              ikon: Icons.search_off,
                              pesan: aktif
                                  ? 'Tidak ada reservasi yang cocok.\nUbah kata kunci atau filter status.'
                                  : 'Belum ada reservasi.',
                              labelAksi: aktif ? 'Reset Filter' : null,
                              onAksi: aktif ? _resetFilter : null,
                            )
                          : LayoutBuilder(
                              builder: (context, c) {
                                // Lebar ≥ 860 px: dua kolom; selebihnya satu kolom.
                                if (c.maxWidth >= 860) {
                                  return GridView.builder(
                                    padding: const EdgeInsets.all(16),
                                    itemCount: hasil.length,
                                    gridDelegate:
                                        const SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: 2,
                                      mainAxisExtent: 140,
                                      crossAxisSpacing: 12,
                                      mainAxisSpacing: 12,
                                    ),
                                    itemBuilder: (context, i) => _kartu(hasil[i]),
                                  );
                                }
                                return ListView(
                                  padding: const EdgeInsets.all(16),
                                  children: [for (final r in hasil) _kartu(r)],
                                );
                              },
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
