import '../data/data_simulasi.dart';

/// Ringkasan utilisasi satu ruang untuk grafik batang Dashboard Bisnis.
class UtilisasiRuang {
  const UtilisasiRuang({
    required this.namaRuang,
    required this.totalPengajuan,
    required this.disetujui,
    required this.totalPesertaDisetujui,
  });

  final String namaRuang;
  final int totalPengajuan;
  final int disetujui;
  final int totalPesertaDisetujui;
}

/// Kumpulan metrik operasional & bisnis yang dihitung murni di Dart dari satu
/// langganan stream reservasi + satu langganan stream ruang.
class MetrikBisnis {
  const MetrikBisnis({
    required this.totalPengajuan,
    required this.menunggu,
    required this.disetujui,
    required this.ditolak,
    required this.tingkatPersetujuan,
    required this.totalPesertaTerlayani,
    required this.ruangTersedia,
    required this.ruangPerbaikan,
    required this.utilisasiPerRuang,
  });

  final int totalPengajuan;
  final int menunggu;
  final int disetujui;
  final int ditolak;

  /// Persentase `disetujui / (disetujui + ditolak) * 100`. Bernilai 0 bila belum
  /// ada keputusan.
  final double tingkatPersetujuan;

  /// Total peserta dari reservasi yang berstatus Disetujui.
  final int totalPesertaTerlayani;
  final int ruangTersedia;
  final int ruangPerbaikan;

  /// Daftar ruang diurutkan dari pengajuan terbanyak ke tersedikit.
  final List<UtilisasiRuang> utilisasiPerRuang;
}

/// Menghitung seluruh metrik Dashboard Bisnis sebagai fungsi murni agar
/// konsisten, cepat, dan mudah diuji dengan unit test.
MetrikBisnis hitungMetrikBisnis({
  required List<Reservasi> reservasi,
  required List<Ruang> ruang,
}) {
  int menunggu = 0;
  int disetujui = 0;
  int ditolak = 0;
  int pesertaTerlayani = 0;

  final perRuangTotal = <String, int>{};
  final perRuangSetuju = <String, int>{};
  final perRuangPeserta = <String, int>{};

  for (final r in ruang) {
    perRuangTotal.putIfAbsent(r.namaRuang, () => 0);
    perRuangSetuju.putIfAbsent(r.namaRuang, () => 0);
    perRuangPeserta.putIfAbsent(r.namaRuang, () => 0);
  }

  for (final res in reservasi) {
    final s = res.status.toLowerCase();
    final nama = res.namaRuang.isEmpty ? 'Ruang lain' : res.namaRuang;
    perRuangTotal[nama] = (perRuangTotal[nama] ?? 0) + 1;

    if (s == 'disetujui') {
      disetujui++;
      pesertaTerlayani += res.peserta;
      perRuangSetuju[nama] = (perRuangSetuju[nama] ?? 0) + 1;
      perRuangPeserta[nama] = (perRuangPeserta[nama] ?? 0) + res.peserta;
    } else if (s == 'ditolak') {
      ditolak++;
    } else {
      menunggu++;
    }
  }

  final diputuskan = disetujui + ditolak;
  final approvalRate = diputuskan == 0 ? 0.0 : (disetujui / diputuskan) * 100.0;

  final tersedia = ruang.where((r) => r.bisaDipesan).length;
  final perbaikan = ruang.length - tersedia;

  final utilisasi = [
    for (final entry in perRuangTotal.entries)
      UtilisasiRuang(
        namaRuang: entry.key,
        totalPengajuan: entry.value,
        disetujui: perRuangSetuju[entry.key] ?? 0,
        totalPesertaDisetujui: perRuangPeserta[entry.key] ?? 0,
      ),
  ]..sort((a, b) {
      final cmp = b.totalPengajuan.compareTo(a.totalPengajuan);
      return cmp != 0 ? cmp : a.namaRuang.compareTo(b.namaRuang);
    });

  return MetrikBisnis(
    totalPengajuan: reservasi.length,
    menunggu: menunggu,
    disetujui: disetujui,
    ditolak: ditolak,
    tingkatPersetujuan: approvalRate,
    totalPesertaTerlayani: pesertaTerlayani,
    ruangTersedia: tersedia,
    ruangPerbaikan: perbaikan,
    utilisasiPerRuang: utilisasi,
  );
}
