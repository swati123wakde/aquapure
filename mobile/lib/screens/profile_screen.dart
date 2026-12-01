import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models.dart';
import '../services/push.dart';
import '../state/auth_controller.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'address_picker_screen.dart';
import 'settings_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final p = auth.profile ?? {};
    final dealer = auth.isDealer;
    final code = p['referralCode'] ?? '';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen())),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          FadeSlideIn(
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                gradient: LinearGradient(
                  colors: dealer ? const [Color(0xFFFF7043), Color(0xFFFFB300)] : const [Color(0xFFFFC107), Color(0xFFFF8F00)],
                ),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 30,
                    backgroundColor: Colors.black.withValues(alpha: 0.15),
                    child: Text(
                      (auth.name.isNotEmpty ? auth.name[0] : '?').toUpperCase(),
                      style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: Colors.black),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          auth.name,
                          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: Colors.black),
                        ),
                        Text(p['email'] ?? '', style: const TextStyle(color: Colors.black87)),
                        Text(p['phone'] ?? '', style: const TextStyle(color: Colors.black87)),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      auth.role.toUpperCase(),
                      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12, color: Colors.black),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (dealer) ...[
            const SectionTitle('Business'),
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p['businessName'] ?? '', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  Text(
                    '${p['city'] ?? ''}${(p['gstin'] ?? '').toString().isNotEmpty ? ' · GSTIN ${p['gstin']}' : ''}',
                    style: TextStyle(color: context.muted),
                  ),
                  const SizedBox(height: 10),
                  StatusBadge(p['dealerStatus'] ?? 'pending'),
                ],
              ),
            ),
          ] else ...[
            const SectionTitle('Refer & earn'),
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Wallet balance', style: TextStyle(color: context.muted)),
                            Text(
                              inr(auth.wallet),
                              style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: AppColors.success),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.card_giftcard_rounded, size: 38, color: AppColors.amber),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Friends get ₹100 when they sign up with your code, and you earn ₹100 too.',
                    style: TextStyle(color: context.muted),
                  ),
                  const SizedBox(height: 12),
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: code));
                      Push.toast('Referral code copied');
                    },
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.amber.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.amber, width: 1.4),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              code,
                              style: TextStyle(
                                fontSize: 21,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 3,
                                color: context.accentText,
                              ),
                            ),
                          ),
                          Icon(Icons.copy_rounded, color: context.accentText, size: 20),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: () => SharePlus.instance.share(
                      ShareParams(
                        text:
                            'Get ₹100 off your first AquaPure order! Sign up in the AquaPure app with my referral code $code 💧',
                      ),
                    ),
                    icon: const Icon(Icons.share_rounded),
                    label: const Text('Share with friends'),
                  ),
                ],
              ),
            ),
          ],
          SectionTitle(
            'Saved addresses',
            trailing: TextButton.icon(
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AddressPickerScreen())),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add'),
            ),
          ),
          if (auth.addresses.isEmpty)
            Panel(
              child: Text('No addresses saved yet.', style: TextStyle(color: context.muted)),
            ),
          for (final a in auth.addresses)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Panel(
                padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
                child: Row(
                  children: [
                    Icon(Icons.location_on_outlined, color: context.accentText),
                    const SizedBox(width: 10),
                    Expanded(child: Text('${a['label']}: ${a['line1']}, ${a['city']} ${a['pincode']}', maxLines: 2)),
                    IconButton(
                      icon: const Icon(Icons.delete_outline, color: AppColors.danger),
                      onPressed: () => auth.removeAddress(a),
                    ),
                  ],
                ),
              ),
            ),
          const SectionTitle('More'),
          Panel(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.settings_outlined, color: context.accentText),
                  title: const Text('Settings'),
                  subtitle: const Text('Theme: dark, light or system'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen())),
                ),
                const Divider(),
                ListTile(
                  leading: Icon(Icons.support_agent_outlined, color: context.accentText),
                  title: const Text('Customer care'),
                  subtitle: const Text('+91 98765 43210'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          OutlinedButton.icon(onPressed: auth.logout, icon: const Icon(Icons.logout_rounded), label: const Text('Sign out')),
        ],
      ),
    );
  }
}
