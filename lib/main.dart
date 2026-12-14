import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'firebase_options.dart';
import 'pages/cek_status_login.dart';

/// Hanya untuk uji lokal: flutter run --dart-define=PAKAI_EMULATOR=true
const bool pakaiEmulator = bool.fromEnvironment('PAKAI_EMULATOR');

Future<void> main() async {
  // Wajib dipanggil sebelum menunggu proses apa pun di main().
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  if (pakaiEmulator) {
    await FirebaseAuth.instance.useAuthEmulator('localhost', 9099);
    FirebaseFirestore.instance.useFirestoreEmulator('localhost', 8080);
  } else {
    // WebChannel streaming default sering terputus oleh proxy/antivirus/HTTP3
    // di Windows sehingga snapshots() tertunda puluhan detik. Long-polling +
    // cache lokal multi-tab menjaga pemuatan Firestore di web tetap cepat.
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: true,
      webPersistentTabManager: WebPersistentMultipleTabManager(),
      webExperimentalForceLongPolling: true,
      webExperimentalLongPollingOptions: WebExperimentalLongPollingOptions(
        timeoutDuration: Duration(seconds: 10),
      ),
    );
  }

  runApp(const RoomBookApp());
}

class RoomBookApp extends StatelessWidget {
  const RoomBookApp({super.key, this.halamanAwal});

  /// Dapat diganti saat widget test agar test tidak perlu Firebase.
  final Widget? halamanAwal;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'RoomBook',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        // Warna primer dari style guide Minggu 4
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF7A1C2E)),
        useMaterial3: true,
      ),
      home: halamanAwal ?? const CekStatusLogin(),
    );
  }
}
