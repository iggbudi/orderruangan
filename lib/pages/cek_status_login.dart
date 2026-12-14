import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/layanan_firestore.dart';
import 'gerbang_peran.dart';
import 'masuk_page.dart';

/// Memilih halaman sesuai status login, lalu meneruskan ke [GerbangPeran]
/// untuk memisahkan antarmuka pemohon (`mahasiswa`/`dosen`) dan pengelola (`admin`).
class CekStatusLogin extends StatelessWidget {
  const CekStatusLogin({super.key, this.layanan});

  final LayananRoomBook? layanan;

  @override
  Widget build(BuildContext context) {
    final layananAktif = layanan ?? LayananFirestore();
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasData) {
          return GerbangPeran(layanan: layananAktif);
        }
        return MasukPage(layanan: layananAktif);
      },
    );
  }
}
