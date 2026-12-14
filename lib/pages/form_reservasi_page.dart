import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/data_simulasi.dart';
import '../services/layanan_firestore.dart';
import '../widgets/keadaan_kosong.dart';
import '../widgets/lebar_konten.dart';

/// Form Reservasi dua mode:
/// - **Tambah** (Minggu 10): memilih ruang dari collection `rooms`, memvalidasi
///   isian, lalu menyimpan dokumen baru ke `reservations`.
/// - **Ubah** (Minggu 11): formulir yang sama dipanggil dengan `reservasiAwal`
///   sehingga isian langsung terisi data lama dan tombol berubah menjadi
///   "Simpan Perubahan" yang memanggil `update()`.
/// - **Ketahanan & Pengujian** (Minggu 14): menangani `snapshot.hasError` dan
///   daftar ruang kosong (BUG-01) serta memvalidasi ulang kapasitas peserta saat
///   ruang diganti (BUG-04).
class FormReservasiPage extends StatefulWidget {
  const FormReservasiPage({
    super.key,
    required this.layanan,
    this.idRuangAwal,
    this.reservasiAwal,
  });

  final LayananRoomBook layanan;
  final String? idRuangAwal;

  /// Jika diisi, form bekerja dalam mode Ubah (Update).
  final Reservasi? reservasiAwal;

  @override
  State<FormReservasiPage> createState() => _FormReservasiPageState();
}

class _FormReservasiPageState extends State<FormReservasiPage> {
  final _formKey = GlobalKey<FormState>();
  final _pesertaFieldKey = GlobalKey<FormFieldState<String>>();
  final _tanggalController = TextEditingController();
  final _pesertaController = TextEditingController();
  final _tujuanController = TextEditingController();

  Ruang? _ruang;
  String? _jam;
  bool _sedangMenyimpan = false;
  int _percobaan = 0;

  bool get _modeUbah => widget.reservasiAwal != null;

  void _cobaLagi() => setState(() => _percobaan++);

  /// Daftar jam baku, ditambah jam lama bila datanya di luar daftar baku agar
  /// Dropdown tidak melempar error "value tidak ada pada items".
  late final List<String> _pilihanJam = () {
    final lama = widget.reservasiAwal?.jam;
    if (lama == null || lama.isEmpty || daftarJam.contains(lama)) {
      return daftarJam;
    }
    return [...daftarJam, lama];
  }();

  @override
  void initState() {
    super.initState();
    final awal = widget.reservasiAwal;
    if (awal != null) {
      _tanggalController.text = awal.tanggal;
      _pesertaController.text = awal.peserta.toString();
      _tujuanController.text = awal.tujuan;
      _jam = awal.jam.isEmpty ? null : awal.jam;
    }
  }

  @override
  void dispose() {
    _tanggalController.dispose();
    _pesertaController.dispose();
    _tujuanController.dispose();
    super.dispose();
  }

  DateTime _tanggalMulaiPicker() {
    final hariIni = DateTime.now();
    final bagian = _tanggalController.text.split('/');
    if (bagian.length == 3) {
      final d = int.tryParse(bagian[0]);
      final m = int.tryParse(bagian[1]);
      final y = int.tryParse(bagian[2]);
      if (d != null && m != null && y != null) {
        final hasil = DateTime(y, m, d);
        if (!hasil.isBefore(DateTime(hariIni.year, hariIni.month, hariIni.day))) {
          return hasil;
        }
      }
    }
    return hariIni;
  }

  Future<void> _pilihTanggal() async {
    final hariIni = DateTime.now();
    final dipilih = await showDatePicker(
      context: context,
      initialDate: _tanggalMulaiPicker(),
      firstDate: hariIni,
      lastDate: hariIni.add(const Duration(days: 30)),
    );
    if (dipilih != null) {
      setState(() {
        final d = dipilih.day.toString().padLeft(2, '0');
        final m = dipilih.month.toString().padLeft(2, '0');
        _tanggalController.text = '$d/$m/${dipilih.year}';
      });
    }
  }

  String? _validasiPeserta(String? nilai) {
    if (nilai == null || nilai.isEmpty) return 'Jumlah peserta wajib diisi';
    final jumlah = int.tryParse(nilai);
    if (jumlah == null) return 'Harus berupa angka';
    if (jumlah <= 0) return 'Jumlah peserta tidak boleh nol';
    if (_ruang != null && jumlah > _ruang!.kapasitas) {
      return 'Melebihi kapasitas ruang (${_ruang!.kapasitas})';
    }
    return null;
  }

  Future<void> _kirim() async {
    final pesan = ScaffoldMessenger.of(context);
    pesan.hideCurrentSnackBar();
    if (!_formKey.currentState!.validate()) {
      pesan.showSnackBar(
        const SnackBar(content: Text('Periksa kembali isian yang ditandai merah')),
      );
      return;
    }

    setState(() => _sedangMenyimpan = true);
    try {
      if (_modeUbah) {
        await widget.layanan.ubahReservasi(
          idReservasi: widget.reservasiAwal!.idReservasi,
          ruang: _ruang!,
          tanggal: _tanggalController.text,
          jamRentang: _jam!,
          peserta: int.parse(_pesertaController.text),
          tujuan: _tujuanController.text.trim(),
        );
      } else {
        await widget.layanan.tambahReservasi(
          ruang: _ruang!,
          tanggal: _tanggalController.text,
          jamRentang: _jam!,
          peserta: int.parse(_pesertaController.text),
          tujuan: _tujuanController.text.trim(),
        );
      }
      if (!mounted) return;
      pesan.showSnackBar(
        SnackBar(
          content: Text(
            _modeUbah
                ? 'Perubahan reservasi tersimpan.'
                : 'Reservasi tersimpan ke Firestore. Status: Menunggu',
          ),
        ),
      );
      Navigator.pop(context, true);
    } on JadwalBentrokException catch (e) {
      if (!mounted) return;
      pesan.showSnackBar(SnackBar(content: Text(e.pesan)));
      setState(() => _sedangMenyimpan = false);
    } on OperasiDitolakException catch (e) {
      if (!mounted) return;
      pesan.showSnackBar(SnackBar(content: Text(e.pesan)));
      setState(() => _sedangMenyimpan = false);
    } catch (_) {
      if (!mounted) return;
      pesan.showSnackBar(
        const SnackBar(
          content: Text(
            'Gagal menyimpan ke Firestore. Periksa koneksi dan Rules.',
          ),
        ),
      );
      setState(() => _sedangMenyimpan = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_modeUbah ? 'Ubah Reservasi' : 'Form Reservasi'),
      ),
      body: StreamBuilder<List<Ruang>>(
        key: ValueKey(_percobaan),
        stream: widget.layanan.streamDaftarRuang(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          // Perbaikan BUG-01 (Minggu 14): tangani galat koneksi pada form.
          if (snapshot.hasError) {
            return KeadaanKosong(
              ikon: Icons.cloud_off,
              pesan:
                  'Gagal memuat daftar ruang.\nPeriksa koneksi atau Security Rules.',
              labelAksi: 'Coba Lagi',
              onAksi: _cobaLagi,
            );
          }

          final semuaRuang = snapshot.data ?? const <Ruang>[];
          final daftarRuang = semuaRuang.where((r) => r.bisaDipesan).toList();
          if (daftarRuang.isEmpty) {
            return KeadaanKosong(
              ikon: Icons.meeting_room_outlined,
              pesan: semuaRuang.isEmpty
                  ? 'Belum ada ruang tersedia untuk dipesan.'
                  : 'Semua ruang sedang dalam status perbaikan.',
              labelAksi: 'Coba Lagi',
              onAksi: _cobaLagi,
            );
          }

          final idDicari = widget.reservasiAwal?.idRuang ?? widget.idRuangAwal;
          if (_ruang == null && idDicari != null) {
            for (final r in daftarRuang) {
              if (r.idRuang == idDicari) {
                _ruang = r;
              }
            }
          }
          if (_ruang != null && !daftarRuang.contains(_ruang)) {
            _ruang = null;
          }

          return LebarKonten(
            lebarMaks: 720,
            child: Form(
              key: _formKey,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Container(
                    margin: const EdgeInsets.only(bottom: 14),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8EBED),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      _modeUbah
                          ? 'Langkah 2 dari 3 · Perbarui isian reservasi'
                          : 'Langkah 2 dari 3 · Isi jadwal dan tujuan',
                      style: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFF7A1C2E),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  DropdownButtonFormField<Ruang>(
                    value: _ruang,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Ruang',
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      for (final r in daftarRuang)
                        DropdownMenuItem(
                          value: r,
                          child: Text('${r.namaRuang} (${r.kapasitas})'),
                        ),
                    ],
                    onChanged: _sedangMenyimpan
                        ? null
                        : (r) {
                            setState(() => _ruang = r);
                            // Perbaikan BUG-04 (Minggu 14): validasi ulang
                            // kapasitas bila jumlah peserta sudah terisi.
                            if (_pesertaController.text.isNotEmpty) {
                              _pesertaFieldKey.currentState?.validate();
                            }
                          },
                    validator: (r) => r == null ? 'Pilih ruang' : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _tanggalController,
                    readOnly: true,
                    onTap: _sedangMenyimpan ? null : _pilihTanggal,
                    decoration: const InputDecoration(
                      labelText: 'Tanggal',
                      suffixIcon: Icon(Icons.calendar_today),
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) =>
                        (v == null || v.isEmpty) ? 'Tanggal wajib diisi' : null,
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    value: _jam,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Jam',
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      for (final j in _pilihanJam)
                        DropdownMenuItem(value: j, child: Text(j)),
                    ],
                    onChanged: _sedangMenyimpan
                        ? null
                        : (j) => setState(() => _jam = j),
                    validator: (j) => j == null ? 'Pilih jam' : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    key: _pesertaFieldKey,
                    controller: _pesertaController,
                    enabled: !_sedangMenyimpan,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'Jumlah peserta',
                      border: OutlineInputBorder(),
                    ),
                    validator: _validasiPeserta,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _tujuanController,
                    enabled: !_sedangMenyimpan,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Tujuan kegiatan',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) {
                        return 'Tujuan kegiatan wajib diisi';
                      }
                      if (v.trim().length < 10) return 'Minimal 10 karakter';
                      return null;
                    },
                  ),
                  if (_modeUbah) ...[
                    const SizedBox(height: 12),
                    const Text(
                      'Status "Menunggu" dipertahankan. Data yang sudah '
                      'disetujui atau ditolak tidak dapat diubah.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ],
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _sedangMenyimpan ? null : _kirim,
                    child: _sedangMenyimpan
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(_modeUbah ? 'Simpan Perubahan' : 'Kirim'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
