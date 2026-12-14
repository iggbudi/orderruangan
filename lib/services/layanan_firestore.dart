import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../data/data_simulasi.dart';

/// Kontrak layanan data RoomBook agar UI terpisah dari detail Firestore
/// dan mudah diuji dengan implementasi memori pada widget test.
abstract class LayananRoomBook {
  Future<void> simpanPenggunaSaatLogin({
    required String uid,
    required String email,
    String? namaLengkap,
    String? nomorTelepon,
  });

  Stream<Pengguna?> streamPenggunaAktif();

  Future<void> isiRuangAwalJikaKosong();

  Stream<List<Ruang>> streamDaftarRuang();

  Stream<List<Reservasi>> streamReservasiSaya();

  /// Multi-role (Admin): seluruh reservasi lintas pengguna untuk dashboard
  /// bisnis dan antrean persetujuan.
  Stream<List<Reservasi>> streamSemuaReservasi();

  Future<void> tambahReservasi({
    required Ruang ruang,
    required String tanggal,
    required String jamRentang,
    required int peserta,
    required String tujuan,
  });

  /// Update (Minggu 11): mengubah reservasi milik pengguna yang masih berstatus
  /// "Menunggu" beserta pengecekan bentrok jadwal terhadap reservasi lain.
  Future<void> ubahReservasi({
    required String idReservasi,
    required Ruang ruang,
    required String tanggal,
    required String jamRentang,
    required int peserta,
    required String tujuan,
  });

  /// Delete (Minggu 11): menghapus satu dokumen reservasi milik pengguna
  /// setelah konfirmasi di UI.
  Future<void> hapusReservasi(String idReservasi);

  /// Multi-role (Admin): memutuskan reservasi berstatus "Menunggu" menjadi
  /// "Disetujui" atau "Ditolak" beserta catatan keputusan.
  Future<void> putuskanReservasi({
    required String idReservasi,
    required String statusBaru,
    String catatanAdmin = '',
  });

  /// Multi-role (Admin): menambah atau memperbarui master data ruang.
  Future<void> simpanRuang(Ruang ruang);

  /// Multi-role (Admin): mengubah status ruang ("tersedia" <-> "perbaikan").
  Future<void> ubahStatusRuang({
    required String idRuang,
    required String statusBaru,
  });

  Future<void> keluar();
}

/// Pengecualian bisnis agar UI dapat menampilkan pesan yang jelas
/// (misalnya ketika jadwal ruang sudah terpesan).
class JadwalBentrokException implements Exception {
  final String pesan;
  const JadwalBentrokException(this.pesan);

  @override
  String toString() => pesan;
}

/// Ditolak bukan karena kesalahan teknis, melainkan karena aturan akses atau
/// aturan bisnis: bukan pemilik dokumen, status sudah dikunci, atau dokumen
/// sudah tidak ada. Pesannya langsung ditampilkan ke pengguna.
class OperasiDitolakException implements Exception {
  final String pesan;
  const OperasiDitolakException(this.pesan);

  @override
  String toString() => pesan;
}

/// Membaca status dokumen dan memastikan operasi ubah/hapus boleh dijalankan.
/// Dipakai bersama oleh LayananFirestore dan LayananMemori agar aturan bisnis
/// hanya ditulis sekali.
void pastikanBolehDiubah({
  required Map<String, dynamic> data,
  required String uidAktif,
  required String aksi,
}) {
  if ((data['id_pengguna'] as String?) != uidAktif) {
    throw OperasiDitolakException(
      'Reservasi ini bukan milik akun Anda, sehingga tidak dapat $aksi.',
    );
  }
  final status = (data['status'] as String?) ?? 'Menunggu';
  if (status.toLowerCase() != 'menunggu') {
    throw OperasiDitolakException(
      'Reservasi berstatus "$status" sudah diputuskan pengelola, '
      'sehingga tidak dapat $aksi.',
    );
  }
}

/// Implementasi Cloud Firestore untuk tiga collection sesuai ERD:
/// `users`, `rooms`, dan `reservations`.
class LayananFirestore implements LayananRoomBook {
  LayananFirestore({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _db = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  @override
  Future<void> simpanPenggunaSaatLogin({
    required String uid,
    required String email,
    String? namaLengkap,
    String? nomorTelepon,
  }) async {
    final docRef = _db.collection('users').doc(uid);
    final snap = await docRef.get();

    final namaBawaan = email.contains('@') ? email.split('@').first : 'Pengguna';
    final namaBersih = (namaLengkap ?? '').trim();

    if (!snap.exists) {
      await docRef.set({
        'id_pengguna': uid,
        'nama_lengkap': namaBersih.isNotEmpty ? namaBersih : namaBawaan,
        'email': email,
        'nomor_telepon': (nomorTelepon ?? '').trim(),
        'peran': 'mahasiswa',
        'dibuat_pada': FieldValue.serverTimestamp(),
      });
    } else if (namaBersih.isNotEmpty || (nomorTelepon ?? '').trim().isNotEmpty) {
      final pembaruan = <String, dynamic>{};
      if (namaBersih.isNotEmpty) pembaruan['nama_lengkap'] = namaBersih;
      if ((nomorTelepon ?? '').trim().isNotEmpty) {
        pembaruan['nomor_telepon'] = nomorTelepon!.trim();
      }
      if (pembaruan.isNotEmpty) {
        await docRef.set(pembaruan, SetOptions(merge: true));
      }
    }
  }

  @override
  Stream<Pengguna?> streamPenggunaAktif() {
    final user = _auth.currentUser;
    if (user == null) return Stream.value(null);

    return _db.collection('users').doc(user.uid).snapshots().map((doc) {
      if (!doc.exists || doc.data() == null) {
        return Pengguna(
          idPengguna: user.uid,
          namaLengkap: user.email?.split('@').first ?? 'Pengguna',
          email: user.email ?? '',
        );
      }
      return Pengguna.fromMap(doc.id, doc.data()!);
    });
  }

  @override
  Future<void> isiRuangAwalJikaKosong() async {
    final cek = await _db.collection('rooms').limit(1).get();
    if (cek.docs.isNotEmpty) return;

    final batch = _db.batch();
    for (final ruang in daftarRuangAwal) {
      final ref = _db.collection('rooms').doc(ruang.idRuang);
      batch.set(ref, ruang.toMap());
    }
    await batch.commit();
  }

  @override
  Stream<List<Ruang>> streamDaftarRuang() {
    return _db.collection('rooms').snapshots().map((snap) {
      final daftar = snap.docs
          .map((d) => Ruang.fromMap(d.id, d.data()))
          .toList()
        ..sort((a, b) => a.namaRuang.compareTo(b.namaRuang));
      return daftar;
    });
  }

  @override
  Stream<List<Reservasi>> streamReservasiSaya() {
    final user = _auth.currentUser;
    if (user == null) return Stream.value(const []);

    // Filter memakai satu field agar tidak memicu kebutuhan composite index
    // di Firestore. Pengurutan waktu dilakukan langsung di sisi Dart.
    return _db
        .collection('reservations')
        .where('id_pengguna', isEqualTo: user.uid)
        .snapshots()
        .map((snap) {
      final daftar =
          snap.docs.map((d) => Reservasi.fromMap(d.id, d.data())).toList();
      daftar.sort((a, b) {
        final ta = a.dibuatPada ?? DateTime.fromMillisecondsSinceEpoch(0);
        final tb = b.dibuatPada ?? DateTime.fromMillisecondsSinceEpoch(0);
        return tb.compareTo(ta);
      });
      return daftar;
    });
  }

  @override
  Stream<List<Reservasi>> streamSemuaReservasi() {
    return _db.collection('reservations').snapshots().map((snap) {
      final daftar =
          snap.docs.map((d) => Reservasi.fromMap(d.id, d.data())).toList();
      daftar.sort((a, b) {
        final ta = a.dibuatPada ?? DateTime.fromMillisecondsSinceEpoch(0);
        final tb = b.dibuatPada ?? DateTime.fromMillisecondsSinceEpoch(0);
        return tb.compareTo(ta);
      });
      return daftar;
    });
  }

  /// Aturan bisnis ERD: satu ruang tidak boleh dipesan dobel pada tanggal dan
  /// jam mulai yang sama (selama belum ditolak). Filter satu field lalu cek di
  /// Dart agar bebas dari composite index Firestore.
  Future<void> _pastikanTidakBentrok({
    required String idRuang,
    required String namaRuang,
    required String tanggal,
    required String jamRentang,
    String? abaikanIdReservasi,
  }) async {
    final (jamMulai, _) = pecahJam(jamRentang);
    final adaDiTanggal = await _db
        .collection('reservations')
        .where('tanggal', isEqualTo: tanggal)
        .get();

    final bentrok = adaDiTanggal.docs.any((doc) {
      if (doc.id == abaikanIdReservasi) return false;
      final data = doc.data();
      final status = (data['status'] as String?) ?? 'Menunggu';
      return data['id_ruang'] == idRuang &&
          data['jam_mulai'] == jamMulai &&
          status.toLowerCase() != 'ditolak';
    });

    if (bentrok) {
      throw JadwalBentrokException(
        '$namaRuang sudah dipesan pada $tanggal pukul $jamRentang.',
      );
    }
  }

  @override
  Future<void> tambahReservasi({
    required Ruang ruang,
    required String tanggal,
    required String jamRentang,
    required int peserta,
    required String tujuan,
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('Pengguna belum masuk.');
    }

    if (!ruang.bisaDipesan) {
      throw OperasiDitolakException(
        '${ruang.namaRuang} sedang dalam status "${ruang.status}" '
        'dan tidak dapat dipesan.',
      );
    }

    await _pastikanTidakBentrok(
      idRuang: ruang.idRuang,
      namaRuang: ruang.namaRuang,
      tanggal: tanggal,
      jamRentang: jamRentang,
    );

    // Ambil nama pemohon dari dokumen users/{uid} (fallback ke email) agar
    // pengelola langsung melihat nama pemohon di daftar persetujuan.
    String namaPemohon = user.email?.split('@').first ?? 'Pengguna';
    try {
      final profil = await _db.collection('users').doc(user.uid).get();
      final nama = (profil.data()?['nama_lengkap'] as String?)?.trim() ?? '';
      if (nama.isNotEmpty) namaPemohon = nama;
    } catch (_) {}

    final (jamMulai, jamSelesai) = pecahJam(jamRentang);
    final docRef = _db.collection('reservations').doc();
    await docRef.set({
      'id_reservasi': docRef.id,
      'id_pengguna': user.uid,
      'nama_pemohon': namaPemohon,
      'id_ruang': ruang.idRuang,
      'nama_ruang': ruang.namaRuang,
      'tanggal': tanggal,
      'jam_mulai': jamMulai,
      'jam_selesai': jamSelesai,
      'jumlah_peserta': peserta,
      'tujuan': tujuan,
      'status': 'Menunggu',
      'dibuat_pada': FieldValue.serverTimestamp(),
      'diubah_pada': null,
    });
  }

  @override
  Future<void> ubahReservasi({
    required String idReservasi,
    required Ruang ruang,
    required String tanggal,
    required String jamRentang,
    required int peserta,
    required String tujuan,
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('Pengguna belum masuk.');
    }

    final docRef = _db.collection('reservations').doc(idReservasi);
    final snap = await docRef.get();
    if (!snap.exists) {
      throw const OperasiDitolakException(
        'Reservasi sudah tidak ada. Mungkin dihapus dari perangkat lain.',
      );
    }

    final data = snap.data()!;
    pastikanBolehDiubah(
      data: data,
      uidAktif: user.uid,
      aksi: 'diubah',
    );

    if (!ruang.bisaDipesan) {
      throw OperasiDitolakException(
        '${ruang.namaRuang} sedang dalam status "${ruang.status}" '
        'dan tidak dapat dipesan.',
      );
    }

    await _pastikanTidakBentrok(
      idRuang: ruang.idRuang,
      namaRuang: ruang.namaRuang,
      tanggal: tanggal,
      jamRentang: jamRentang,
      abaikanIdReservasi: idReservasi,
    );

    final (jamMulai, jamSelesai) = pecahJam(jamRentang);
    // .update() hanya mengubah field yang disebut, sehingga field audit
    // dibuat_pada dan id_pengguna tetap utuh.
    await docRef.update({
      'id_ruang': ruang.idRuang,
      'nama_ruang': ruang.namaRuang,
      'tanggal': tanggal,
      'jam_mulai': jamMulai,
      'jam_selesai': jamSelesai,
      'jumlah_peserta': peserta,
      'tujuan': tujuan,
      'diubah_pada': FieldValue.serverTimestamp(),
    });
  }

  @override
  Future<void> hapusReservasi(String idReservasi) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('Pengguna belum masuk.');
    }

    final docRef = _db.collection('reservations').doc(idReservasi);
    final snap = await docRef.get();
    if (!snap.exists) {
      throw const OperasiDitolakException(
        'Reservasi sudah tidak ada. Mungkin dihapus dari perangkat lain.',
      );
    }

    pastikanBolehDiubah(
      data: snap.data()!,
      uidAktif: user.uid,
      aksi: 'dihapus',
    );

    await docRef.delete();
  }

  Future<Pengguna> _pastikanAdmin() async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('Pengguna belum masuk.');
    }
    final snap = await _db.collection('users').doc(user.uid).get();
    final pengguna = snap.exists && snap.data() != null
        ? Pengguna.fromMap(snap.id, snap.data()!)
        : Pengguna(
            idPengguna: user.uid,
            namaLengkap: user.email?.split('@').first ?? 'Pengguna',
            email: user.email ?? '',
          );
    if (!pengguna.adalahAdmin) {
      throw const OperasiDitolakException(
        'Aksi ini hanya dapat dilakukan oleh akun pengelola (admin).',
      );
    }
    return pengguna;
  }

  @override
  Future<void> putuskanReservasi({
    required String idReservasi,
    required String statusBaru,
    String catatanAdmin = '',
  }) async {
    if (statusBaru != 'Disetujui' && statusBaru != 'Ditolak') {
      throw const OperasiDitolakException(
        'Status keputusan hanya boleh Disetujui atau Ditolak.',
      );
    }
    final catatanBersih = catatanAdmin.trim();
    if (statusBaru == 'Ditolak' && catatanBersih.length < 5) {
      throw const OperasiDitolakException(
        'Alasan penolakan wajib diisi minimal 5 karakter.',
      );
    }

    final admin = await _pastikanAdmin();
    final docRef = _db.collection('reservations').doc(idReservasi);
    final snap = await docRef.get();
    if (!snap.exists || snap.data() == null) {
      throw const OperasiDitolakException(
        'Reservasi sudah tidak ada. Mungkin dibatalkan pemohon.',
      );
    }

    final data = snap.data()!;
    final statusLama = (data['status'] as String?) ?? 'Menunggu';
    if (statusLama.toLowerCase() != 'menunggu') {
      throw OperasiDitolakException(
        'Reservasi sudah berstatus "$statusLama" dan tidak dapat diputuskan ulang.',
      );
    }

    if (statusBaru == 'Disetujui') {
      final res = Reservasi.fromMap(snap.id, data);
      await _pastikanTidakBentrok(
        idRuang: res.idRuang,
        namaRuang: res.namaRuang,
        tanggal: res.tanggal,
        jamRentang: res.jam,
        abaikanIdReservasi: idReservasi,
      );
    }

    await docRef.update({
      'status': statusBaru,
      'catatan_admin': catatanBersih,
      'diputuskan_oleh':
          admin.namaLengkap.isNotEmpty ? admin.namaLengkap : admin.email,
      'diputuskan_pada': FieldValue.serverTimestamp(),
    });
  }

  @override
  Future<void> simpanRuang(Ruang ruang) async {
    await _pastikanAdmin();
    final id = ruang.idRuang.trim().isNotEmpty
        ? ruang.idRuang.trim()
        : ruang.namaRuang
            .trim()
            .toLowerCase()
            .replaceAll(RegExp(r'[^a-z0-9]+'), '-');
    final bersih = Ruang(
      idRuang: id,
      namaRuang: ruang.namaRuang.trim(),
      lokasiGedung: ruang.lokasiGedung.trim(),
      lantai: ruang.lantai,
      kapasitas: ruang.kapasitas,
      fasilitas: ruang.fasilitas,
      status: ruang.status,
    );
    await _db.collection('rooms').doc(id).set(bersih.toMap());
  }

  @override
  Future<void> ubahStatusRuang({
    required String idRuang,
    required String statusBaru,
  }) async {
    await _pastikanAdmin();
    await _db.collection('rooms').doc(idRuang).update({'status': statusBaru});
  }

  @override
  Future<void> keluar() => _auth.signOut();
}

/// Implementasi lokal di memori untuk kebutuhan widget test dan pratinjau
/// tanpa memerlukan project atau koneksi Firebase.
/// Sejak Minggu 14 mendukung simulasi koneksi gagal ([gagalMuat], [gagalTulis])
/// untuk menguji keadaan galat dan tombol "Coba Lagi" secara deterministik.
class LayananMemori implements LayananRoomBook {
  LayananMemori({
    Pengguna? penggunaAwal,
    List<Ruang>? ruangAwal,
    List<Reservasi>? reservasiAwal,
    bool gagalMuat = false,
    bool gagalTulis = false,
  })  : _gagalMuat = gagalMuat,
        _gagalTulis = gagalTulis,
        _pengguna = penggunaAwal ??
            const Pengguna(
              idPengguna: 'uid-simulasi',
              namaLengkap: 'Rani Mahasiswa',
              email: 'rani@unisbank.ac.id',
              nomorTelepon: '081234567890',
              peran: 'mahasiswa',
            ),
        _ruang = List<Ruang>.from(ruangAwal ?? daftarRuangAwal),
        _reservasi = List<Reservasi>.from(
          reservasiAwal ??
              [
                Reservasi(
                  idReservasi: 'res-awal-1',
                  idPengguna: 'uid-simulasi',
                  idRuang: 'lab-komputer-2',
                  namaRuang: 'Lab Komputer 2',
                  tanggal: '16/11/2026',
                  jamMulai: '10.00',
                  jamSelesai: '12.00',
                  peserta: 20,
                  tujuan: 'Rapat panitia seminar kampus',
                  status: 'Menunggu',
                  dibuatPada: DateTime(2026, 11, 14, 9, 0),
                ),
              ],
        );

  bool _gagalMuat;
  bool _gagalTulis;
  Pengguna _pengguna;
  final List<Ruang> _ruang;
  final List<Reservasi> _reservasi;

  final _penggunaCtrl = StreamController<Pengguna?>.broadcast();
  final _ruangCtrl = StreamController<List<Ruang>>.broadcast();
  final _reservasiCtrl = StreamController<List<Reservasi>>.broadcast();
  final _semuaReservasiCtrl = StreamController<List<Reservasi>>.broadcast();

  void _emitReservasi() {
    _reservasiCtrl.add(_urutkanTerbaru());
    _semuaReservasiCtrl.add(_urutkanSemuaTerbaru());
  }

  List<Reservasi> _urutkanSemuaTerbaru() {
    final salinan = List<Reservasi>.from(_reservasi);
    salinan.sort((a, b) {
      final ta = a.dibuatPada ?? DateTime.fromMillisecondsSinceEpoch(0);
      final tb = b.dibuatPada ?? DateTime.fromMillisecondsSinceEpoch(0);
      return tb.compareTo(ta);
    });
    return salinan;
  }

  /// Mengubah peran pengguna aktif di memori (untuk uji multi-role).
  void aturPengguna(Pengguna pengguna) {
    _pengguna = pengguna;
    _penggunaCtrl.add(_pengguna);
    _emitReservasi();
  }

  /// Mengubah mode simulasi koneksi gagal di tengah pengujian (mis. untuk
  /// memverifikasi pemulihan saat pengguna menekan "Coba Lagi").
  void aturSimulasiGagal({bool? gagalMuat, bool? gagalTulis}) {
    if (gagalMuat != null) _gagalMuat = gagalMuat;
    if (gagalTulis != null) _gagalTulis = gagalTulis;
  }

  List<Reservasi> get daftarReservasiSaatIni => List.unmodifiable(_reservasi);

  @override
  Future<void> simpanPenggunaSaatLogin({
    required String uid,
    required String email,
    String? namaLengkap,
    String? nomorTelepon,
  }) async {
    if (_gagalTulis) {
      throw Exception('Koneksi terputus saat menyimpan profil.');
    }
    _pengguna = Pengguna(
      idPengguna: uid,
      namaLengkap: (namaLengkap ?? '').trim().isNotEmpty
          ? namaLengkap!.trim()
          : _pengguna.namaLengkap,
      email: email,
      nomorTelepon: nomorTelepon ?? _pengguna.nomorTelepon,
      peran: _pengguna.peran,
      dibuatPada: _pengguna.dibuatPada ?? DateTime.now(),
    );
    _penggunaCtrl.add(_pengguna);
  }

  @override
  Stream<Pengguna?> streamPenggunaAktif() async* {
    if (_gagalMuat) {
      yield* Stream<Pengguna?>.error(
        Exception('Tidak dapat terhubung ke server.'),
      );
      return;
    }
    yield _pengguna;
    yield* _penggunaCtrl.stream;
  }

  @override
  Future<void> isiRuangAwalJikaKosong() async {
    if (_gagalMuat) {
      throw Exception('Tidak dapat terhubung ke server.');
    }
    if (_ruang.isEmpty) {
      _ruang.addAll(daftarRuangAwal);
      _ruangCtrl.add(List.unmodifiable(_ruang));
    }
  }

  @override
  Stream<List<Ruang>> streamDaftarRuang() async* {
    if (_gagalMuat) {
      yield* Stream<List<Ruang>>.error(
        Exception('Tidak dapat terhubung ke server.'),
      );
      return;
    }
    yield List.unmodifiable(_ruang);
    yield* _ruangCtrl.stream;
  }

  @override
  Stream<List<Reservasi>> streamReservasiSaya() async* {
    if (_gagalMuat) {
      yield* Stream<List<Reservasi>>.error(
        Exception('Tidak dapat terhubung ke server.'),
      );
      return;
    }
    yield _urutkanTerbaru();
    yield* _reservasiCtrl.stream;
  }

  @override
  Stream<List<Reservasi>> streamSemuaReservasi() async* {
    if (_gagalMuat) {
      yield* Stream<List<Reservasi>>.error(
        Exception('Tidak dapat terhubung ke server.'),
      );
      return;
    }
    yield _urutkanSemuaTerbaru();
    yield* _semuaReservasiCtrl.stream;
  }

  List<Reservasi> _urutkanTerbaru() {
    final salinan = _reservasi
        .where((r) => r.idPengguna == _pengguna.idPengguna)
        .toList();
    salinan.sort((a, b) {
      final ta = a.dibuatPada ?? DateTime.fromMillisecondsSinceEpoch(0);
      final tb = b.dibuatPada ?? DateTime.fromMillisecondsSinceEpoch(0);
      return tb.compareTo(ta);
    });
    return salinan;
  }

  @override
  Future<void> tambahReservasi({
    required Ruang ruang,
    required String tanggal,
    required String jamRentang,
    required int peserta,
    required String tujuan,
  }) async {
    if (_gagalTulis) {
      throw Exception('Koneksi terputus saat menyimpan reservasi.');
    }
    if (!ruang.bisaDipesan) {
      throw OperasiDitolakException(
        '${ruang.namaRuang} sedang dalam status "${ruang.status}" '
        'dan tidak dapat dipesan.',
      );
    }
    final (jamMulai, jamSelesai) = pecahJam(jamRentang);

    final bentrok = _reservasi.any(
      (r) =>
          r.idRuang == ruang.idRuang &&
          r.tanggal == tanggal &&
          r.jamMulai == jamMulai &&
          r.status.toLowerCase() != 'ditolak',
    );
    if (bentrok) {
      throw JadwalBentrokException(
        '${ruang.namaRuang} sudah dipesan pada $tanggal pukul $jamRentang.',
      );
    }

    _reservasi.add(
      Reservasi(
        idReservasi: 'res-${_reservasi.length + 1}',
        idPengguna: _pengguna.idPengguna,
        namaPemohon: _pengguna.namaLengkap,
        idRuang: ruang.idRuang,
        namaRuang: ruang.namaRuang,
        tanggal: tanggal,
        jamMulai: jamMulai,
        jamSelesai: jamSelesai,
        peserta: peserta,
        tujuan: tujuan,
        status: 'Menunggu',
        dibuatPada: DateTime.now(),
      ),
    );
    _emitReservasi();
  }

  @override
  Future<void> ubahReservasi({
    required String idReservasi,
    required Ruang ruang,
    required String tanggal,
    required String jamRentang,
    required int peserta,
    required String tujuan,
  }) async {
    if (_gagalTulis) {
      throw Exception('Koneksi terputus saat memperbarui reservasi.');
    }
    final indeks =
        _reservasi.indexWhere((r) => r.idReservasi == idReservasi);
    if (indeks < 0) {
      throw const OperasiDitolakException(
        'Reservasi sudah tidak ada. Mungkin dihapus dari perangkat lain.',
      );
    }

    final lama = _reservasi[indeks];
    pastikanBolehDiubah(
      data: lama.toMap(),
      uidAktif: _pengguna.idPengguna,
      aksi: 'diubah',
    );

    final (jamMulai, jamSelesai) = pecahJam(jamRentang);
    final bentrok = _reservasi.any(
      (r) =>
          r.idReservasi != idReservasi &&
          r.idRuang == ruang.idRuang &&
          r.tanggal == tanggal &&
          r.jamMulai == jamMulai &&
          r.status.toLowerCase() != 'ditolak',
    );
    if (bentrok) {
      throw JadwalBentrokException(
        '${ruang.namaRuang} sudah dipesan pada $tanggal pukul $jamRentang.',
      );
    }

    _reservasi[indeks] = lama.copyWith(
      idRuang: ruang.idRuang,
      namaRuang: ruang.namaRuang,
      tanggal: tanggal,
      jamMulai: jamMulai,
      jamSelesai: jamSelesai,
      peserta: peserta,
      tujuan: tujuan,
      diubahPada: DateTime.now(),
    );
    _emitReservasi();
  }

  @override
  Future<void> hapusReservasi(String idReservasi) async {
    if (_gagalTulis) {
      throw Exception('Koneksi terputus saat menghapus reservasi.');
    }
    final indeks =
        _reservasi.indexWhere((r) => r.idReservasi == idReservasi);
    if (indeks < 0) {
      throw const OperasiDitolakException(
        'Reservasi sudah tidak ada. Mungkin dihapus dari perangkat lain.',
      );
    }

    pastikanBolehDiubah(
      data: _reservasi[indeks].toMap(),
      uidAktif: _pengguna.idPengguna,
      aksi: 'dihapus',
    );

    _reservasi.removeAt(indeks);
    _emitReservasi();
  }

  @override
  Future<void> putuskanReservasi({
    required String idReservasi,
    required String statusBaru,
    String catatanAdmin = '',
  }) async {
    if (_gagalTulis) {
      throw Exception('Koneksi terputus saat menyimpan keputusan.');
    }
    if (!_pengguna.adalahAdmin) {
      throw const OperasiDitolakException(
        'Aksi ini hanya dapat dilakukan oleh akun pengelola (admin).',
      );
    }
    if (statusBaru != 'Disetujui' && statusBaru != 'Ditolak') {
      throw const OperasiDitolakException(
        'Status keputusan hanya boleh Disetujui atau Ditolak.',
      );
    }
    final catatanBersih = catatanAdmin.trim();
    if (statusBaru == 'Ditolak' && catatanBersih.length < 5) {
      throw const OperasiDitolakException(
        'Alasan penolakan wajib diisi minimal 5 karakter.',
      );
    }

    final indeks =
        _reservasi.indexWhere((r) => r.idReservasi == idReservasi);
    if (indeks < 0) {
      throw const OperasiDitolakException(
        'Reservasi sudah tidak ada. Mungkin dibatalkan pemohon.',
      );
    }
    final lama = _reservasi[indeks];
    if (!lama.bisaDiubah) {
      throw OperasiDitolakException(
        'Reservasi sudah berstatus "${lama.status}" dan tidak dapat diputuskan ulang.',
      );
    }

    if (statusBaru == 'Disetujui') {
      final bentrok = _reservasi.any(
        (r) =>
            r.idReservasi != idReservasi &&
            r.idRuang == lama.idRuang &&
            r.tanggal == lama.tanggal &&
            r.jamMulai == lama.jamMulai &&
            r.status.toLowerCase() != 'ditolak',
      );
      if (bentrok) {
        throw JadwalBentrokException(
          '${lama.namaRuang} sudah dipesan pada ${lama.tanggal} pukul ${lama.jam}.',
        );
      }
    }

    _reservasi[indeks] = lama.copyWith(
      status: statusBaru,
      catatanAdmin: catatanBersih,
      diputuskanOleh: _pengguna.namaLengkap,
      diputuskanPada: DateTime.now(),
    );
    _emitReservasi();
  }

  @override
  Future<void> simpanRuang(Ruang ruang) async {
    if (_gagalTulis) {
      throw Exception('Koneksi terputus saat menyimpan ruang.');
    }
    if (!_pengguna.adalahAdmin) {
      throw const OperasiDitolakException(
        'Aksi ini hanya dapat dilakukan oleh akun pengelola (admin).',
      );
    }
    final id = ruang.idRuang.trim().isNotEmpty
        ? ruang.idRuang.trim()
        : ruang.namaRuang
            .trim()
            .toLowerCase()
            .replaceAll(RegExp(r'[^a-z0-9]+'), '-');
    final bersih = Ruang(
      idRuang: id,
      namaRuang: ruang.namaRuang.trim(),
      lokasiGedung: ruang.lokasiGedung.trim(),
      lantai: ruang.lantai,
      kapasitas: ruang.kapasitas,
      fasilitas: ruang.fasilitas,
      status: ruang.status,
    );
    final idx = _ruang.indexWhere((r) => r.idRuang == id);
    if (idx >= 0) {
      _ruang[idx] = bersih;
    } else {
      _ruang.add(bersih);
    }
    _ruang.sort((a, b) => a.namaRuang.compareTo(b.namaRuang));
    _ruangCtrl.add(List.unmodifiable(_ruang));
  }

  @override
  Future<void> ubahStatusRuang({
    required String idRuang,
    required String statusBaru,
  }) async {
    if (_gagalTulis) {
      throw Exception('Koneksi terputus saat mengubah status ruang.');
    }
    if (!_pengguna.adalahAdmin) {
      throw const OperasiDitolakException(
        'Aksi ini hanya dapat dilakukan oleh akun pengelola (admin).',
      );
    }
    final idx = _ruang.indexWhere((r) => r.idRuang == idRuang);
    if (idx < 0) return;
    _ruang[idx] = _ruang[idx].copyWith(status: statusBaru);
    _ruangCtrl.add(List.unmodifiable(_ruang));
  }

  @override
  Future<void> keluar() async {}
}
