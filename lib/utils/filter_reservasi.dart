import '../data/data_simulasi.dart';

/// Logika pencarian dan filter reservasi (Minggu 13).
///
/// Dipisahkan dari widget agar dapat diuji tanpa membangun antarmuka, dan agar
/// aturan penyaringan hanya ditulis di satu tempat: bilah pencarian dan chip
/// status memakai fungsi yang sama.
const String statusSemua = 'Semua';
const List<String> statusTersedia = [
  statusSemua,
  'Menunggu',
  'Disetujui',
  'Ditolak',
];

/// Menyaring daftar reservasi berdasarkan kata kunci dan status.
///
/// - [kataKunci] dicocokkan (tanpa membedakan huruf besar/kecil) pada nama
///   ruang dan tujuan. Spasi berlebih diabaikan.
/// - [status] harus salah satu dari [statusTersedia]; [statusSemua] berarti
///   tanpa penyaringan status.
List<Reservasi> saringReservasi(
  List<Reservasi> daftar, {
  String kataKunci = '',
  String status = statusSemua,
}) {
  final kunci = kataKunci.trim().toLowerCase();
  final statusDicari = status.trim().toLowerCase();

  return daftar.where((r) {
    final cocokStatus = statusDicari.isEmpty ||
        statusDicari == statusSemua.toLowerCase() ||
        r.status.toLowerCase() == statusDicari;

    if (!cocokStatus) return false;
    if (kunci.isEmpty) return true;

    return r.namaRuang.toLowerCase().contains(kunci) ||
        r.tujuan.toLowerCase().contains(kunci) ||
        r.tanggal.contains(kunci) ||
        r.namaPemohon.toLowerCase().contains(kunci);
  }).toList();
}

/// Menghitung jumlah reservasi per status untuk ringkasan dashboard.
///
/// Kunci yang selalu ada: `Menunggu`, `Disetujui`, `Ditolak`, dan `total`.
/// Status lain (mis. data lama) tetap dihitung ke dalam `total`.
Map<String, int> hitungStatus(List<Reservasi> daftar) {
  final hasil = <String, int>{
    'Menunggu': 0,
    'Disetujui': 0,
    'Ditolak': 0,
  };
  for (final r in daftar) {
    final kunci = r.status.isEmpty ? 'Menunggu' : r.status;
    hasil[kunci] = (hasil[kunci] ?? 0) + 1;
  }
  hasil['total'] = daftar.length;
  return hasil;
}

/// Apakah penyaringan sedang aktif (kata kunci terisi atau status dipilih).
bool filterAktif({String kataKunci = '', String status = statusSemua}) =>
    kataKunci.trim().isNotEmpty || status != statusSemua;
