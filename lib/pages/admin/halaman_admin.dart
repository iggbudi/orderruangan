import 'package:flutter/material.dart';

import '../../services/layanan_firestore.dart';
import 'dashboard_admin_page.dart';
import 'kelola_ruang_page.dart';
import 'persetujuan_page.dart';

/// Wadah navigasi khusus peran **Pengelola (Admin)** dengan 3 tujuan utama:
/// 1. Dashboard Bisnis (KPI, approval rate, utilisasi ruang)
/// 2. Persetujuan (approve/reject reservasi lintas pengguna)
/// 3. Kelola Ruang (master ruang & status tersedia/perbaikan)
class HalamanAdmin extends StatefulWidget {
  const HalamanAdmin({super.key, required this.layanan});

  final LayananRoomBook layanan;

  @override
  State<HalamanAdmin> createState() => _HalamanAdminState();
}

class _HalamanAdminState extends State<HalamanAdmin> {
  int _indeks = 0;

  @override
  void initState() {
    super.initState();
    widget.layanan.isiRuangAwalJikaKosong().catchError((_) {});
  }

  void _pilih(int indeks) => setState(() => _indeks = indeks);

  Widget _isiTab() {
    return IndexedStack(
      index: _indeks,
      children: [
        DashboardAdminPage(
          layanan: widget.layanan,
          onBukaPersetujuan: () => _pilih(1),
          onBukaKelolaRuang: () => _pilih(2),
        ),
        PersetujuanPage(layanan: widget.layanan),
        KelolaRuangPage(layanan: widget.layanan),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool layarLebar = MediaQuery.sizeOf(context).width >= 600;

    if (layarLebar) {
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: _indeks,
              onDestinationSelected: _pilih,
              labelType: NavigationRailLabelType.all,
              destinations: const [
                NavigationRailDestination(
                  icon: Icon(Icons.insights_outlined),
                  selectedIcon: Icon(Icons.insights),
                  label: Text('Dashboard'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.fact_check_outlined),
                  selectedIcon: Icon(Icons.fact_check),
                  label: Text('Persetujuan'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.meeting_room_outlined),
                  selectedIcon: Icon(Icons.meeting_room),
                  label: Text('Kelola Ruang'),
                ),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(child: _isiTab()),
          ],
        ),
      );
    }

    return Scaffold(
      body: _isiTab(),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _indeks,
        onDestinationSelected: _pilih,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.insights_outlined),
            selectedIcon: Icon(Icons.insights),
            label: 'Dashboard',
          ),
          NavigationDestination(
            icon: Icon(Icons.fact_check_outlined),
            selectedIcon: Icon(Icons.fact_check),
            label: 'Persetujuan',
          ),
          NavigationDestination(
            icon: Icon(Icons.meeting_room_outlined),
            selectedIcon: Icon(Icons.meeting_room),
            label: 'Kelola Ruang',
          ),
        ],
      ),
    );
  }
}
