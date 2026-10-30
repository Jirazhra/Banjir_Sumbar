import 'package:flutter/material.dart';

import '../screens/curah_hujan_screen.dart';
import '../screens/donation_screen.dart';
import '../theme/app_theme.dart';

class AppBottomNavigationBar extends StatelessWidget {
  const AppBottomNavigationBar({super.key, this.currentIndex = 0});
  final int currentIndex;

  @override
  Widget build(BuildContext context) => BottomNavigationBar(
    key: const Key('app-bottom-navigation'), currentIndex: currentIndex, type: BottomNavigationBarType.fixed,
    selectedItemColor: AppTheme.primary, unselectedItemColor: AppTheme.textPrimary,
    onTap: (index) {
      if (index == 0) Navigator.of(context).popUntil((route) => route.isFirst);
      if (index == 1) Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const CurahHujanScreen()));
      if (index == 2) Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const DonationScreen()));
      if (index == 3) Navigator.of(context).pushNamed('/reports');
    },
    items: const [
      BottomNavigationBarItem(icon: Icon(Icons.home_outlined), label: 'Beranda'),
      BottomNavigationBarItem(icon: Icon(Icons.water_drop_outlined), label: 'Curah hujan'),
      BottomNavigationBarItem(icon: Icon(Icons.volunteer_activism_outlined), label: 'Donasi'),
      BottomNavigationBarItem(icon: Icon(Icons.assignment_outlined), label: 'Laporan'),
    ],
  );
}
