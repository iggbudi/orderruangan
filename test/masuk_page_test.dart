import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:roombook/pages/masuk_page.dart';
import 'package:roombook/services/layanan_firestore.dart';
import 'package:roombook/utils/validasi_auth.dart';

void main() {
  Future<void> bukaHalaman(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(home: MasukPage(layanan: LayananMemori())),
    );
  }

  testWidgets('Masuk: kolom kosong ditolak', (tester) async {
    await bukaHalaman(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Masuk'));
    await tester.pump();
    expect(find.text('Email wajib diisi'), findsOneWidget);
    expect(find.text('Password wajib diisi'), findsOneWidget);
  });

  testWidgets('Daftar: nama wajib dan password harus sama', (tester) async {
    await bukaHalaman(tester);
    await tester.tap(find.text('Belum punya akun? Daftar'));
    await tester.pump();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email'),
      'tamu@contoh.test',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      'rahasia1',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Ulangi password'),
      'rahasia2',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Daftar'));
    await tester.pump();
    expect(find.text('Nama lengkap wajib diisi'), findsOneWidget);
    expect(find.text('Password tidak sama'), findsOneWidget);
  });

  test('Aturan email dan password', () {
    expect(validasiEmail(''), 'Email wajib diisi');
    expect(validasiEmail('tamu@contoh'), 'Format email belum benar');
    expect(validasiEmail('tamu@contoh.test'), isNull);
    expect(validasiPassword('12345'), 'Password minimal 6 karakter');
    expect(validasiPassword('123456'), isNull);
  });

  test('Kode error diterjemahkan', () {
    expect(pesanKesalahanAuth('invalid-credential'), 'Email atau password salah');
    expect(pesanKesalahanAuth('wrong-password'), 'Email atau password salah');
    expect(
      pesanKesalahanAuth('email-already-in-use'),
      'Email sudah terdaftar. Silakan masuk.',
    );
    expect(
      pesanKesalahanAuth('kode-lain'),
      'Terjadi kesalahan. Silakan coba lagi.',
    );
  });
}
