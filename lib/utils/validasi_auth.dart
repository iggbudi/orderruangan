/// Aturan kolom login. Mengembalikan null bila valid (pola Minggu 7).
String? validasiEmail(String? nilai) {
  final email = nilai?.trim() ?? '';
  if (email.isEmpty) return 'Email wajib diisi';
  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
    return 'Format email belum benar';
  }
  return null;
}

String? validasiPassword(String? nilai) {
  if (nilai == null || nilai.isEmpty) return 'Password wajib diisi';
  if (nilai.length < 6) return 'Password minimal 6 karakter';
  return null;
}

/// Menerjemahkan kode FirebaseAuthException ke pesan untuk pengguna.
String pesanKesalahanAuth(String kode) {
  switch (kode) {
    // Project baru umumnya mengirim invalid-credential untuk email tak
    // terdaftar maupun password salah, agar email tidak dapat ditebak.
    case 'invalid-credential':
    case 'wrong-password':
    case 'user-not-found':
      return 'Email atau password salah';
    case 'invalid-email':
      return 'Format email belum benar';
    case 'email-already-in-use':
      return 'Email sudah terdaftar. Silakan masuk.';
    case 'weak-password':
      return 'Password terlalu lemah, minimal 6 karakter';
    case 'too-many-requests':
      return 'Terlalu banyak percobaan. Coba lagi nanti.';
    case 'network-request-failed':
      return 'Tidak dapat terhubung. Periksa koneksi internet.';
    case 'operation-not-allowed':
      return 'Login email/password belum diaktifkan di Firebase Console';
    default:
      return 'Terjadi kesalahan. Silakan coba lagi.';
  }
}
