import 'package:flutter/material.dart';

import '../../data/data_simulasi.dart';
import '../../services/layanan_firestore.dart';
import '../../utils/metrik_bisnis.dart';
import '../../widgets/keadaan_kosong.dart';
import '../../widgets/lebar_konten.dart';

/// Dashboard Bisnis & Operasional untuk peran **Pengelola (Admin)**.
///
/// Seluruh KPI, tingkat persetujuan, total peserta terlayani, dan grafik
/// utilisasi per ruang dihitung oleh fungsi murni [hitungMetrikBisnis] dari
/// satu langganan stream reservasi + satu langganan stream ruang.
class DashboardAdminPage extends StatefulWidget {
  const DashboardAdminPage({
    super.key,
    required this.layanan,
    this.onBukaPersetujuan,
    this.onBukaKelolaRuang,
  });

  final LayananRoomBook layanan;
  final VoidCallback? onBukaPersetujuan;
  final VoidCallback? onBukaKelolaRuang;

  @override
  State<DashboardAdminPage> createState() => _DashboardAdminPageState();
}

class _DashboardAdminPageState extends State<DashboardAdminPage> {
  int _percobaan = 0;

  void _cobaLagi() => setState(() => _percobaan++);

  Widget _kartuKpi({
    required String judul,
    required String nilai,
    required String subjudul,
    required Color warna,
    required IconData ikon,
    VoidCallback? onTap,
  }) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(ikon, size: 18, color: warna),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      judul,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF475569),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              Text(
                nilai,
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  color: warna,
                ),
              ),
              Text(
                subjudul,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _grafikUtilisasi(List<UtilisasiRuang> daftar) {
    if (daftar.isEmpty) {
      return const Text('Belum ada data ruang untuk dianalisis.');
    }
    final maks = daftar
        .map((e) => e.totalPengajuan)
        .fold<int>(0, (a, b) => a > b ? a : b);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Utilisasi & Permintaan per Ruang',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            const Text(
              'Urutan ruang dari jumlah pengajuan terbanyak beserta peserta disetujui.',
              style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            ),
            const SizedBox(height: 14),
            for (final u in daftar) ...[
              Row(
                children: [
                  Expanded(
                    child: Text(
                      u.namaRuang,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text(
                    '${u.totalPengajuan} pengajuan · ${u.disetujui} disetujui · ${u.totalPesertaDisetujui} peserta',
                    style: const TextStyle(fontSize: 12, color: Color(0xFF475569)),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: maks == 0 ? 0 : u.totalPengajuan / maks,
                  minHeight: 10,
                  backgroundColor: const Color(0xFFF1F5F9),
                  color: const Color(0xFF7A1C2E),
                ),
              ),
              const SizedBox(height: 12),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard Bisnis'),
        actions: [
          const Padding(
            padding: EdgeInsets.only(right: 4),
            child: Chip(
              label: Text('Admin', style: TextStyle(fontSize: 12)),
              visualDensity: VisualDensity.compact,
            ),
          ),
          IconButton(
            tooltip: 'Keluar',
            icon: const Icon(Icons.logout),
            onPressed: () => widget.layanan.keluar(),
          ),
        ],
      ),
      body: StreamBuilder<List<Reservasi>>(
        key: ValueKey('admin-res-$_percobaan'),
        stream: widget.layanan.streamSemuaReservasi(),
        builder: (context, snapRes) {
          if (snapRes.connectionState == ConnectionState.waiting &&
              !snapRes.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapRes.hasError) {
            return KeadaanKosong(
              ikon: Icons.cloud_off,
              pesan:
                  'Gagal memuat data reservasi bisnis.\nPeriksa koneksi atau Security Rules.',
              labelAksi: 'Coba Lagi',
              onAksi: _cobaLagi,
            );
          }

          return StreamBuilder<List<Ruang>>(
            key: ValueKey('admin-ruang-$_percobaan'),
            stream: widget.layanan.streamDaftarRuang(),
            builder: (context, snapRuang) {
              final daftarRes = snapRes.data ?? const <Reservasi>[];
              final daftarRuang = snapRuang.data ?? const <Ruang>[];
              final metrik = hitungMetrikBisnis(
                reservasi: daftarRes,
                ruang: daftarRuang,
              );
              final antrean = daftarRes.where((r) => r.bisaDiubah).take(5).toList();

              return LebarKonten(
                lebarMaks: 1080,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    StreamBuilder<Pengguna?>(
                      stream: widget.layanan.streamPenggunaAktif(),
                      builder: (context, snapUser) {
                        final nama = snapUser.data?.namaLengkap ?? 'Pengelola';
                        return Text(
                          'Ringkasan Operasional · $nama',
                          style: Theme.of(context).textTheme.titleLarge,
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    LayoutBuilder(
                      builder: (context, c) {
                        final kolom = c.maxWidth >= 780 ? 4 : 2;
                        return GridView.count(
                          crossAxisCount: kolom,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                          childAspectRatio: kolom == 4 ? 1.65 : 1.55,
                          children: [
                            _kartuKpi(
                              judul: 'Total Pengajuan',
                              nilai: '${metrik.totalPengajuan}',
                              subjudul:
                                  '${metrik.disetujui} setuju · ${metrik.ditolak} tolak',
                              warna: const Color(0xFF1E293B),
                              ikon: Icons.assignment_outlined,
                            ),
                            _kartuKpi(
                              judul: 'Perlu Keputusan',
                              nilai: '${metrik.menunggu}',
                              subjudul: metrik.menunggu > 0
                                  ? 'Ketuk untuk buka antrean'
                                  : 'Semua antrean beres',
                              warna: const Color(0xFF7A1C2E),
                              ikon: Icons.pending_actions,
                              onTap: widget.onBukaPersetujuan,
                            ),
                            _kartuKpi(
                              judul: 'Tingkat Persetujuan',
                              nilai:
                                  '${metrik.tingkatPersetujuan.toStringAsFixed(0)}%',
                              subjudul: 'Dari keputusan final',
                              warna: const Color(0xFF15803D),
                              ikon: Icons.verified_outlined,
                            ),
                            _kartuKpi(
                              judul: 'Peserta Terlayani',
                              nilai: '${metrik.totalPesertaTerlayani}',
                              subjudul:
                                  'Ruang: ${metrik.ruangTersedia} aktif · ${metrik.ruangPerbaikan} perbaikan',
                              warna: const Color(0xFF2563EB),
                              ikon: Icons.groups_outlined,
                              onTap: widget.onBukaKelolaRuang,
                            ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    _grafikUtilisasi(metrik.utilisasiPerRuang),
                    const SizedBox(height: 16),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Expanded(
                                  child: Text(
                                    'Antrean Menunggu Keputusan',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                TextButton(
                                  onPressed: widget.onBukaPersetujuan,
                                  child: const Text('Lihat Semua'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            if (antrean.isEmpty)
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 12),
                                child: Text(
                                  'Tidak ada pengajuan yang menunggu keputusan saat ini.',
                                  style: TextStyle(color: Color(0xFF64748B)),
                                ),
                              )
                            else
                              for (final r in antrean)
                                ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: const Icon(
                                    Icons.schedule,
                                    color: Color(0xFF7A1C2E),
                                  ),
                                  title: Text(
                                    '${r.namaRuang} · ${r.namaPemohon.isNotEmpty ? r.namaPemohon : 'Pemohon'}',
                                  ),
                                  subtitle: Text(
                                    '${r.tanggal} · ${r.jam} · ${r.peserta} orang · ${r.tujuan}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  trailing: const Icon(Icons.chevron_right),
                                  onTap: widget.onBukaPersetujuan,
                                ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
