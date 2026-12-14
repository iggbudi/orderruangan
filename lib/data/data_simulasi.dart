import 'package:cloud_firestore/cloud_firestore.dart';

/// Model data dan data awal RoomBook sesuai ERD untuk tiga collection Firestore:
/// `users`, `rooms`, dan `reservations`.
///
/// Nilai DateTime dan Timestamp disimpan konsisten agar model dapat diuji
/// baik dengan Cloud Firestore asli maupun dalam unit/widget test tanpa Firebase.

DateTime? _bacaTanggalWaktu(dynamic nilai) {
  if (nilai == null) return null;
  if (nilai is Timestamp) return nilai.toDate();
  if (nilai is DateTime) return nilai;
  if (nilai is String) return DateTime.tryParse(nilai);
  return null;
}

/// Memecah rentang waktu '08.00–10.00' (atau '08.00-10.00') menjadi
/// pasangan (jamMulai, jamSelesai).
(String, String) pecahJam(String rentang) {
  final bagian = rentang.split(RegExp(r'[–-]'));
  if (bagian.length >= 2) {
    return (bagian[0].trim(), bagian[1].trim());
  }
  return (rentang.trim(), '');
}

class Pengguna {
  final String idPengguna;
  final String namaLengkap;
  final String email;
  final String nomorTelepon;
  final String peran;
  final DateTime? dibuatPada;

  const Pengguna({
    required this.idPengguna,
    required this.namaLengkap,
    required this.email,
    this.nomorTelepon = '',
    this.peran = 'mahasiswa',
    this.dibuatPada,
  });

  /// True bila akun berperan sebagai pengelola/admin (multi-role ERD).
  bool get adalahAdmin => peran.toLowerCase() == 'admin';

  factory Pengguna.fromMap(String id, Map<String, dynamic> map) {
    return Pengguna(
      idPengguna: (map['id_pengguna'] as String?) ?? id,
      namaLengkap: (map['nama_lengkap'] as String?) ?? '',
      email: (map['email'] as String?) ?? '',
      nomorTelepon: (map['nomor_telepon'] as String?) ?? '',
      peran: (map['peran'] as String?) ?? 'mahasiswa',
      dibuatPada: _bacaTanggalWaktu(map['dibuat_pada']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id_pengguna': idPengguna,
      'nama_lengkap': namaLengkap,
      'email': email,
      'nomor_telepon': nomorTelepon,
      'peran': peran,
      'dibuat_pada': dibuatPada != null
          ? Timestamp.fromDate(dibuatPada!)
          : FieldValue.serverTimestamp(),
    };
  }
}

class Ruang {
  final String idRuang;
  final String namaRuang;
  final String lokasiGedung;
  final int lantai;
  final int kapasitas;
  final List<String> fasilitas;
  final String status;

  const Ruang({
    required this.idRuang,
    required this.namaRuang,
    required this.lokasiGedung,
    required this.lantai,
    required this.kapasitas,
    required this.fasilitas,
    this.status = 'tersedia',
  });

  /// Alias singkat untuk kompatibilitas tampilan Minggu 7/9.
  String get nama => namaRuang;

  /// Hanya ruang berstatus "tersedia" yang dapat dipesan pemohon.
  bool get bisaDipesan => status.toLowerCase() == 'tersedia';

  Ruang copyWith({
    String? namaRuang,
    String? lokasiGedung,
    int? lantai,
    int? kapasitas,
    List<String>? fasilitas,
    String? status,
  }) {
    return Ruang(
      idRuang: idRuang,
      namaRuang: namaRuang ?? this.namaRuang,
      lokasiGedung: lokasiGedung ?? this.lokasiGedung,
      lantai: lantai ?? this.lantai,
      kapasitas: kapasitas ?? this.kapasitas,
      fasilitas: fasilitas ?? this.fasilitas,
      status: status ?? this.status,
    );
  }

  factory Ruang.fromMap(String id, Map<String, dynamic> map) {
    final rawFasilitas = map['fasilitas'];
    final daftarFasilitas = rawFasilitas is List
        ? rawFasilitas.map((e) => e.toString()).toList()
        : <String>[];

    return Ruang(
      idRuang: (map['id_ruang'] as String?) ?? id,
      namaRuang: (map['nama_ruang'] as String?) ?? '',
      lokasiGedung: (map['lokasi_gedung'] as String?) ?? '',
      lantai: (map['lantai'] as num?)?.toInt() ?? 1,
      kapasitas: (map['kapasitas'] as num?)?.toInt() ?? 0,
      fasilitas: daftarFasilitas,
      status: (map['status'] as String?) ?? 'tersedia',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id_ruang': idRuang,
      'nama_ruang': namaRuang,
      'lokasi_gedung': lokasiGedung,
      'lantai': lantai,
      'kapasitas': kapasitas,
      'fasilitas': fasilitas,
      'status': status,
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Ruang &&
          runtimeType == other.runtimeType &&
          idRuang == other.idRuang;

  @override
  int get hashCode => idRuang.hashCode;
}

class Reservasi {
  final String idReservasi;
  final String idPengguna;
  final String idRuang;
  final String namaRuang;
  final String tanggal;
  final String jamMulai;
  final String jamSelesai;
  final int peserta;
  final String tujuan;
  final String status;
  final DateTime? dibuatPada;

  /// Diisi saat dokumen diperbarui (audit trail Minggu 11).
  final DateTime? diubahPada;

  /// Denormalisasi nama pemohon agar admin melihat siapa pemohonnya tanpa join.
  final String namaPemohon;

  /// Catatan / alasan keputusan dari pengelola (khususnya saat Ditolak).
  final String catatanAdmin;

  /// Nama/email pengelola yang memutuskan reservasi.
  final String diputuskanOleh;

  /// Waktu keputusan pengelola.
  final DateTime? diputuskanPada;

  const Reservasi({
    required this.idReservasi,
    required this.idPengguna,
    required this.idRuang,
    required this.namaRuang,
    required this.tanggal,
    required this.jamMulai,
    required this.jamSelesai,
    required this.peserta,
    required this.tujuan,
    this.status = 'Menunggu',
    this.dibuatPada,
    this.diubahPada,
    this.namaPemohon = '',
    this.catatanAdmin = '',
    this.diputuskanOleh = '',
    this.diputuskanPada,
  });

  String get jam =>
      jamSelesai.isEmpty ? jamMulai : '$jamMulai–$jamSelesai';

  /// Aturan bisnis Minggu 11: hanya reservasi berstatus "Menunggu" yang boleh
  /// diubah atau dihapus oleh pemiliknya. Status lain dikunci agar data yang
  /// sudah diputuskan pengelola tidak berubah diam-diam.
  bool get bisaDiubah => status.toLowerCase() == 'menunggu';

  Reservasi copyWith({
    String? idRuang,
    String? namaRuang,
    String? tanggal,
    String? jamMulai,
    String? jamSelesai,
    int? peserta,
    String? tujuan,
    String? status,
    DateTime? diubahPada,
    String? namaPemohon,
    String? catatanAdmin,
    String? diputuskanOleh,
    DateTime? diputuskanPada,
  }) {
    return Reservasi(
      idReservasi: idReservasi,
      idPengguna: idPengguna,
      idRuang: idRuang ?? this.idRuang,
      namaRuang: namaRuang ?? this.namaRuang,
      tanggal: tanggal ?? this.tanggal,
      jamMulai: jamMulai ?? this.jamMulai,
      jamSelesai: jamSelesai ?? this.jamSelesai,
      peserta: peserta ?? this.peserta,
      tujuan: tujuan ?? this.tujuan,
      status: status ?? this.status,
      dibuatPada: dibuatPada,
      diubahPada: diubahPada ?? this.diubahPada,
      namaPemohon: namaPemohon ?? this.namaPemohon,
      catatanAdmin: catatanAdmin ?? this.catatanAdmin,
      diputuskanOleh: diputuskanOleh ?? this.diputuskanOleh,
      diputuskanPada: diputuskanPada ?? this.diputuskanPada,
    );
  }

  factory Reservasi.fromMap(String id, Map<String, dynamic> map) {
    return Reservasi(
      idReservasi: id,
      idPengguna: (map['id_pengguna'] as String?) ?? '',
      idRuang: (map['id_ruang'] as String?) ?? '',
      namaRuang: (map['nama_ruang'] as String?) ?? '',
      tanggal: (map['tanggal'] as String?) ?? '',
      jamMulai: (map['jam_mulai'] as String?) ?? '',
      jamSelesai: (map['jam_selesai'] as String?) ?? '',
      peserta: (map['jumlah_peserta'] as num?)?.toInt() ?? 0,
      tujuan: (map['tujuan'] as String?) ?? '',
      status: (map['status'] as String?) ?? 'Menunggu',
      dibuatPada: _bacaTanggalWaktu(map['dibuat_pada']),
      diubahPada: _bacaTanggalWaktu(map['diubah_pada']),
      namaPemohon: (map['nama_pemohon'] as String?) ?? '',
      catatanAdmin: (map['catatan_admin'] as String?) ?? '',
      diputuskanOleh: (map['diputuskan_oleh'] as String?) ?? '',
      diputuskanPada: _bacaTanggalWaktu(map['diputuskan_pada']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (idReservasi.isNotEmpty) 'id_reservasi': idReservasi,
      'id_pengguna': idPengguna,
      'id_ruang': idRuang,
      'nama_ruang': namaRuang,
      'tanggal': tanggal,
      'jam_mulai': jamMulai,
      'jam_selesai': jamSelesai,
      'jumlah_peserta': peserta,
      'tujuan': tujuan,
      'status': status,
      'dibuat_pada': dibuatPada != null
          ? Timestamp.fromDate(dibuatPada!)
          : FieldValue.serverTimestamp(),
      'diubah_pada':
          diubahPada != null ? Timestamp.fromDate(diubahPada!) : null,
      if (namaPemohon.isNotEmpty) 'nama_pemohon': namaPemohon,
      if (catatanAdmin.isNotEmpty) 'catatan_admin': catatanAdmin,
      if (diputuskanOleh.isNotEmpty) 'diputuskan_oleh': diputuskanOleh,
      if (diputuskanPada != null)
        'diputuskan_pada': Timestamp.fromDate(diputuskanPada!),
    };
  }
}

/// Data awal untuk mengisi collection `rooms` secara otomatis jika masih kosong.
const List<Ruang> daftarRuangAwal = [
  Ruang(
    idRuang: 'ruang-seminar-a',
    namaRuang: 'Ruang Seminar A',
    lokasiGedung: 'Gedung Utama',
    lantai: 2,
    kapasitas: 40,
    fasilitas: ['Proyektor', 'Sound System', 'AC'],
    status: 'tersedia',
  ),
  Ruang(
    idRuang: 'lab-komputer-1',
    namaRuang: 'Lab Komputer 1',
    lokasiGedung: 'Gedung FTII',
    lantai: 3,
    kapasitas: 30,
    fasilitas: ['30 PC', 'Proyektor', 'Wi-Fi'],
    status: 'tersedia',
  ),
  Ruang(
    idRuang: 'lab-komputer-2',
    namaRuang: 'Lab Komputer 2',
    lokasiGedung: 'Gedung FTII',
    lantai: 3,
    kapasitas: 30,
    fasilitas: ['30 PC', 'Papan Tulis', 'Wi-Fi'],
    status: 'tersedia',
  ),
  Ruang(
    idRuang: 'ruang-rapat-3',
    namaRuang: 'Ruang Rapat 3',
    lokasiGedung: 'Gedung Rektorat',
    lantai: 1,
    kapasitas: 12,
    fasilitas: ['TV Layar Lebar', 'AC', 'Meja Bundar'],
    status: 'tersedia',
  ),
];

const List<String> daftarJam = [
  '08.00–10.00',
  '10.00–12.00',
  '13.00–15.00',
  '15.00–17.00',
];
