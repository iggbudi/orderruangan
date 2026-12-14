import 'package:flutter/material.dart';

/// Widget yang dipakai ulang untuk keadaan kosong maupun galat koneksi.
/// Sejak Minggu 14 mendukung tombol aksi opsional (mis. "Coba Lagi" atau
/// "Reset Filter") agar pengguna tidak terjebak di layar buntu.
class KeadaanKosong extends StatelessWidget {
  const KeadaanKosong({
    super.key,
    required this.ikon,
    required this.pesan,
    this.labelAksi,
    this.onAksi,
  });

  final IconData ikon;
  final String pesan;
  final String? labelAksi;
  final VoidCallback? onAksi;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(ikon, size: 64, color: Theme.of(context).colorScheme.outline),
            const SizedBox(height: 16),
            Text(pesan, textAlign: TextAlign.center),
            if (labelAksi != null && onAksi != null) ...[
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: onAksi,
                child: Text(labelAksi!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
