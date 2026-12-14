// Konfigurasi project Firebase roombook-contoh (aplikasi RoomBook Web).
import 'package:firebase_core/firebase_core.dart';

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform => web;

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyDpc2vyoD2w1XN3cFxkTC2MDM6F6aY2SI0',
    appId: '1:910105526212:web:1167909b4e14d2b41eee91',
    messagingSenderId: '910105526212',
    projectId: 'roombook-contoh',
    authDomain: 'roombook-contoh.firebaseapp.com',
  );
}
