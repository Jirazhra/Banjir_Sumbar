import 'package:flutter/material.dart';

import '../screens/curah_hujan_screen.dart';
import '../screens/donation_screen.dart';
import '../theme/app_theme.dart';

class AppBottomNavigationBar extends StatelessWidget {
  const AppBottomNavigationBar({this.currentIndex = 0, this.onTap, super.key});

  final int currentIndex;
  final ValueChanged<int>? onTap;

  void _navigate(BuildContext context, int index) {
    if (index == 0) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    } else if (index == 1) {
      Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => const CurahHujanScreen()));
    } else if (index == 2) {
      Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => const DonationScreen()));
    } else if (index == 3) {
      Navigator.of(context).pushNamed('/reports');
    }
  }

  @override
  Widget build(BuildContext context) => BottomNavigationBar(
    currentIndex: currentIndex,
    type: BottomNavigationBarType.fixed,
    selectedItemColor: AppTheme.primary,
    unselectedItemColor: AppTheme.textPrimary,
    onTap: onTap ?? (index) => _navigate(context, index),
    items: const [
      BottomNavigationBarItem(
        icon: Icon(Icons.home_outlined),
        activeIcon: Icon(Icons.home),
        label: 'Beranda',
      ),
      BottomNavigationBarItem(
        icon: Icon(Icons.water_drop_outlined),
        label: 'Curah hujan',
      ),
      BottomNavigationBarItem(
        icon: Icon(Icons.volunteer_activism_outlined),
        label: 'Donasi',
      ),
      BottomNavigationBarItem(
        icon: Icon(Icons.assignment_outlined),
        label: 'Laporan',
      ),
    ],
  );
}
