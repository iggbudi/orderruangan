import 'package:flutter/material.dart';

import '../data/data_simulasi.dart';
import '../services/layanan_firestore.dart';
import 'admin/halaman_admin.dart';
import 'halaman_utama.dart';

/// Memilih antarmuka berdasarkan peran pengguna aktif di collection `users`:
/// - `peran == 'admin'` -> [HalamanAdmin] (Dashboard Bisnis, Persetujuan, Kelola Ruang)
/// - `mahasiswa` / `dosen` -> [HalamanUtama] (Beranda, Daftar Ruang, Reservasi Saya)
///
/// Dipisahkan dari [CekStatusLogin] agar perutean multi-role dapat diuji
/// langsung di widget test menggunakan [LayananMemori] tanpa FirebaseAuth.
class GerbangPeran extends StatelessWidget {
  const GerbangPeran({super.key, required this.layanan});

  final LayananRoomBook layanan;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Pengguna?>(
      stream: layanan.streamPenggunaAktif(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final pengguna = snapshot.data;
        if (pengguna != null && pengguna.adalahAdmin) {
          return HalamanAdmin(layanan: layanan);
        }
        return HalamanUtama(layanan: layanan);
      },
    );
  }
}
