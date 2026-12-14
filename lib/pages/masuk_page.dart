import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/layanan_firestore.dart';
import '../utils/validasi_auth.dart';

/// Satu halaman untuk dua mode: Masuk dan Daftar.
/// Saat berhasil masuk atau daftar, profil disimpan ke collection `users`.
class MasukPage extends StatefulWidget {
  const MasukPage({super.key, this.layanan});

  final LayananRoomBook? layanan;

  @override
  State<MasukPage> createState() => _MasukPageState();
}

class _MasukPageState extends State<MasukPage> {
  final _formKey = GlobalKey<FormState>();
  final _namaController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _ulangPasswordController = TextEditingController();

  bool _modeDaftar = false;
  bool _sedangProses = false;

  @override
  void dispose() {
    _namaController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _ulangPasswordController.dispose();
    super.dispose();
  }

  void _gantiMode() {
    setState(() {
      _modeDaftar = !_modeDaftar;
      _namaController.clear();
      _ulangPasswordController.clear();
    });
    _formKey.currentState?.reset();
  }

  String? _validasiNama(String? nilai) {
    if (!_modeDaftar) return null;
    if (nilai == null || nilai.trim().isEmpty) return 'Nama lengkap wajib diisi';
    return null;
  }

  String? _validasiUlangPassword(String? nilai) {
    if (nilai == null || nilai.isEmpty) return 'Ulangi password';
    if (nilai != _passwordController.text) return 'Password tidak sama';
    return null;
  }

  Future<void> _kirim() async {
    if (!_formKey.currentState!.validate()) return;

    final pesan = ScaffoldMessenger.of(context);
    pesan.hideCurrentSnackBar();
    setState(() => _sedangProses = true);

    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final layanan = widget.layanan ?? LayananFirestore();

    try {
      final UserCredential cred;
      if (_modeDaftar) {
        cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
      } else {
        cred = await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
      }
      final user = cred.user;
      if (user != null) {
        await layanan.simpanPenggunaSaatLogin(
          uid: user.uid,
          email: user.email ?? email,
          namaLengkap: _modeDaftar ? _namaController.text.trim() : null,
        );
      }
      // Berhasil: CekStatusLogin mengganti halaman secara otomatis.
    } on FirebaseAuthException catch (e) {
      pesan.showSnackBar(SnackBar(content: Text(pesanKesalahanAuth(e.code))));
      if (mounted) setState(() => _sedangProses = false);
    } catch (_) {
      pesan.showSnackBar(
        const SnackBar(content: Text('Gagal menyimpan profil pengguna.')),
      );
      if (mounted) setState(() => _sedangProses = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final judul = _modeDaftar ? 'Daftar' : 'Masuk';

    return Scaffold(
      appBar: AppBar(title: Text(judul)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Form(
            key: _formKey,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'RoomBook',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 24),
                if (_modeDaftar) ...[
                  TextFormField(
                    controller: _namaController,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Nama lengkap',
                      border: OutlineInputBorder(),
                    ),
                    validator: _validasiNama,
                  ),
                  const SizedBox(height: 16),
                ],
                TextFormField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    border: OutlineInputBorder(),
                  ),
                  validator: validasiEmail,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _passwordController,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Password',
                    border: OutlineInputBorder(),
                  ),
                  validator: validasiPassword,
                ),
                if (_modeDaftar) ...[
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _ulangPasswordController,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Ulangi password',
                      border: OutlineInputBorder(),
                    ),
                    validator: _validasiUlangPassword,
                  ),
                ],
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _sedangProses ? null : _kirim,
                  child: _sedangProses
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(judul),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: _sedangProses ? null : _gantiMode,
                  child: Text(
                    _modeDaftar
                        ? 'Sudah punya akun? Masuk'
                        : 'Belum punya akun? Daftar',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
