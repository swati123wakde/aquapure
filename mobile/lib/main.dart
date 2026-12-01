import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'firebase_options.dart';
import 'screens/auth/dealer_pending_screen.dart';
import 'screens/auth/login_screen.dart';
import 'screens/main_shell.dart';
import 'services/push.dart';
import 'state/auth_controller.dart';
import 'state/cart_controller.dart';
import 'state/products_controller.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  final theme = ThemeController();
  await theme.load();
  Push.init();
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: theme),
        ChangeNotifierProvider(create: (_) => AuthController()),
        ChangeNotifierProvider(create: (_) => ProductsController()),
        // Cart follows the signed-in user and their role (customer vs approved dealer).
        ChangeNotifierProxyProvider<AuthController, CartController>(
          create: (_) => CartController(),
          update: (_, auth, cart) {
            final c = cart ?? CartController();
            c.bind(auth.user?.uid, auth.isDealer && auth.dealerApproved);
            return c;
          },
        ),
      ],
      child: const AquaPureApp(),
    ),
  );
}

class AquaPureApp extends StatelessWidget {
  const AquaPureApp({super.key});

  @override
  Widget build(BuildContext context) {
    final mode = context.watch<ThemeController>().mode;
    return MaterialApp(
      title: 'AquaPure',
      debugShowCheckedModeBanner: false,
      navigatorKey: Push.navigatorKey,
      scaffoldMessengerKey: Push.messengerKey,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: mode,
      themeAnimationDuration: const Duration(milliseconds: 350),
      builder: (context, child) {
        final dark = Theme.of(context).brightness == Brightness.dark;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
          child: child!,
        );
      },
      home: const AuthGate(),
    );
  }
}

/// Decides what to show: login → (dealer waiting for approval) → main app.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final Widget page;
    if (auth.initializing) {
      page = const Splash();
    } else if (auth.user == null) {
      page = const LoginScreen();
    } else if (auth.profile == null) {
      page = const Splash(text: 'Setting up your account…');
    } else if (auth.isDealer && !auth.dealerApproved) {
      page = const DealerPendingScreen();
    } else {
      page = const MainShell();
    }
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 400),
      child: KeyedSubtree(key: ValueKey(page.runtimeType), child: page),
    );
  }
}

class Splash extends StatelessWidget {
  final String? text;
  const Splash({super.key, this.text});

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.water_drop_rounded, size: 64, color: AppColors.amber),
          const SizedBox(height: 18),
          const SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 2.5)),
          if (text != null) ...[const SizedBox(height: 12), Text(text!, style: TextStyle(color: context.muted))],
        ],
      ),
    ),
  );
}
