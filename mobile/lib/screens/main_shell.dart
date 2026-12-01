import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/auth_controller.dart';
import '../state/cart_controller.dart';
import '../theme.dart';
import 'cart_screen.dart';
import 'home_screen.dart';
import 'orders_screen.dart';
import 'profile_screen.dart';
import 'service_screen.dart';

/// Bottom-tab shell. Dealers don't see the Service tab and get a "Bulk order" cart.
class MainShell extends StatefulWidget {
  const MainShell({super.key});
  static void goTo(BuildContext context, int index) => context.findAncestorStateOfType<_MainShellState>()?.go(index);

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;
  void go(int i) => setState(() => _index = i);

  @override
  Widget build(BuildContext context) {
    final dealer = context.watch<AuthController>().isDealer;
    final count = context.watch<CartController>().count;
    final pages = <Widget>[
      const HomeScreen(),
      const CartScreen(),
      const OrdersScreen(),
      if (!dealer) const ServiceScreen(),
      const ProfileScreen(),
    ];
    final index = _index.clamp(0, pages.length - 1);
    return Scaffold(
      body: IndexedStack(index: index, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: go,
        destinations: [
          const NavigationDestination(icon: Icon(Icons.water_drop_outlined), selectedIcon: Icon(Icons.water_drop), label: 'Shop'),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: count > 0,
              label: Text('$count'),
              backgroundColor: AppColors.danger,
              child: const Icon(Icons.shopping_cart_outlined),
            ),
            selectedIcon: Badge(
              isLabelVisible: count > 0,
              label: Text('$count'),
              backgroundColor: AppColors.danger,
              child: const Icon(Icons.shopping_cart),
            ),
            label: dealer ? 'Bulk order' : 'Cart',
          ),
          const NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long),
            label: 'Orders',
          ),
          if (!dealer)
            const NavigationDestination(icon: Icon(Icons.build_outlined), selectedIcon: Icon(Icons.build), label: 'Service'),
          const NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }
}
