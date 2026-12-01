import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../state/auth_controller.dart';
import '../../theme.dart';

class RegisterScreen extends StatefulWidget {
  final String role;
  const RegisterScreen({super.key, required this.role});
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  late String _role = widget.role;
  final _c = {
    for (final k in ['name', 'email', 'phone', 'password', 'business', 'gstin', 'city', 'referral']) k: TextEditingController(),
  };
  bool _busy = false;

  String _v(String k) => _c[k]!.text.trim();
  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _submit() async {
    final phone = _v('phone').replaceAll(RegExp(r'\D'), '');
    final phone10 = phone.length > 10 ? phone.substring(phone.length - 10) : phone;
    if (_v('name').isEmpty || _v('email').isEmpty || _c['password']!.text.isEmpty)
      return _snack('Name, email and password are required.');
    if (!RegExp(r'^[6-9]\d{9}$').hasMatch(phone10)) return _snack('Enter a valid 10-digit mobile number.');
    if (_role == 'dealer' && (_v('business').isEmpty || _v('city').isEmpty))
      return _snack('Business name and city are required.');
    setState(() => _busy = true);
    final auth = context.read<AuthController>();
    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final msg = await auth.register(
        name: _v('name'),
        email: _v('email'),
        phone: phone10,
        password: _c['password']!.text,
        role: _role,
        businessName: _v('business'),
        gstin: _v('gstin').toUpperCase(),
        city: _v('city'),
        referral: _v('referral'),
      );
      nav.popUntil((r) => r.isFirst);
      if (msg != null) messenger.showSnackBar(SnackBar(content: Text(msg)));
    } catch (e) {
      _snack(authErrorMessage(e));
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _field(
    String k,
    String label,
    IconData icon, {
    TextInputType? type,
    bool obscure = false,
    TextCapitalization caps = TextCapitalization.none,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: TextField(
      controller: _c[k],
      keyboardType: type,
      obscureText: obscure,
      textCapitalization: caps,
      decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon)),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final dealer = _role == 'dealer';
    return Scaffold(
      appBar: AppBar(title: const Text('Create account')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
        children: [
          Text(
            'I am a',
            style: TextStyle(color: context.muted, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'customer', label: Text('Customer'), icon: Icon(Icons.person_outline)),
              ButtonSegment(value: 'dealer', label: Text('Dealer'), icon: Icon(Icons.storefront_outlined)),
            ],
            selected: {_role},
            onSelectionChanged: (s) => setState(() => _role = s.first),
          ),
          const SizedBox(height: 16),
          AnimatedSize(
            duration: const Duration(milliseconds: 250),
            child: dealer
                ? Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.dealer.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'Dealers get wholesale pricing and bulk ordering after our team approves the account.',
                      style: TextStyle(color: AppColors.dealer, fontWeight: FontWeight.w600),
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
          _field('name', 'Full name', Icons.person_outline, caps: TextCapitalization.words),
          _field('email', 'Email', Icons.mail_outline, type: TextInputType.emailAddress),
          _field('phone', 'Mobile number', Icons.phone_outlined, type: TextInputType.phone),
          _field('password', 'Password (min 6 characters)', Icons.lock_outline, obscure: true),
          if (dealer) ...[
            _field('business', 'Business name', Icons.store_outlined, caps: TextCapitalization.words),
            _field('gstin', 'GSTIN (optional)', Icons.description_outlined, caps: TextCapitalization.characters),
            _field('city', 'City', Icons.location_city_outlined, caps: TextCapitalization.words),
          ] else
            _field(
              'referral',
              'Referral code (optional) — get ₹100',
              Icons.card_giftcard_outlined,
              caps: TextCapitalization.characters,
            ),
          const SizedBox(height: 6),
          FilledButton(
            style: dealer ? FilledButton.styleFrom(backgroundColor: AppColors.dealer, foregroundColor: Colors.white) : null,
            onPressed: _busy ? null : _submit,
            child: _busy
                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                : Text(dealer ? 'Apply as dealer' : 'Create account'),
          ),
        ],
      ),
    );
  }
}
