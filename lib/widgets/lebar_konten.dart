import 'package:flutter/material.dart';

/// Membatasi lebar isi halaman agar tetap nyaman dibaca di layar lebar.
///
/// Satu basis kode Flutter dipakai untuk ponsel dan browser. Di ponsel isi
/// memakai seluruh lebar layar; di browser (mis. 1920 px) teks tidak dibiarkan
/// melebar sampai ujung sehingga alur tetap terbaca dan konsisten.
class LebarKonten extends StatelessWidget {
  const LebarKonten({super.key, required this.child, this.lebarMaks = 900});

  final Widget child;
  final double lebarMaks;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: lebarMaks),
        child: child,
      ),
    );
  }
}
