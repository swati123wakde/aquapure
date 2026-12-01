import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../state/auth_controller.dart';
import '../../theme.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false, _hide = true;

  Future<void> _submit() async {
    if (_email.text.isEmpty || _password.text.isEmpty) return _snack('Enter email and password.');
    setState(() => _busy = true);
    try {
      await context.read<AuthController>().login(_email.text, _password.text);
    } catch (e) {
      _snack(authErrorMessage(e));
      if (mounted) setState(() => _busy = false);
    }
  }

  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 30),
            Center(
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.6, end: 1),
                duration: const Duration(milliseconds: 700),
                curve: Curves.elasticOut,
                builder: (_, v, child) => Transform.scale(scale: v, child: child),
                child: Container(
                  width: 88,
                  height: 88,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(26),
                    gradient: const LinearGradient(colors: [Color(0xFFFFC107), Color(0xFFFF8F00)]),
                    boxShadow: [
                      BoxShadow(color: AppColors.amber.withValues(alpha: 0.35), blurRadius: 30, offset: const Offset(0, 10)),
                    ],
                  ),
                  child: const Icon(Icons.water_drop_rounded, size: 48, color: Colors.black),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Center(
              child: Text('AquaPure', style: TextStyle(fontSize: 32, fontWeight: FontWeight.w900)),
            ),
            Center(
              child: Text('Pure water, delivered & serviced.', style: TextStyle(color: context.muted)),
            ),
            const SizedBox(height: 36),
            const Text('Welcome back', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text('Customers and dealers sign in here.', style: TextStyle(color: context.muted)),
            const SizedBox(height: 20),
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.mail_outline)),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _password,
              obscureText: _hide,
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                labelText: 'Password',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                  onPressed: () => setState(() => _hide = !_hide),
                ),
              ),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: _busy
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.black))
                  : const Text('Sign in'),
            ),
            const SizedBox(height: 14),
            OutlinedButton(
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const RegisterScreen(role: 'customer'))),
              child: const Text('Create customer account'),
            ),
            const SizedBox(height: 10),
            TextButton.icon(
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const RegisterScreen(role: 'dealer'))),
              icon: const Icon(Icons.storefront_outlined, color: AppColors.dealer),
              label: const Text(
                'Register as a Dealer',
                style: TextStyle(color: AppColors.dealer, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
