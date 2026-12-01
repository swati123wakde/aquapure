import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../state/auth_controller.dart';
import '../../widgets/common.dart';

/// Shown until an admin approves the dealer. The profile is a live Firestore stream,
/// so this screen switches to the wholesale store the moment "Approve" is clicked in the admin panel.
class DealerPendingScreen extends StatelessWidget {
  const DealerPendingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final p = auth.profile ?? {};
    final rejected = p['dealerStatus'] == 'rejected';
    return Scaffold(
      appBar: AppBar(title: const Text('Dealer account')),
      body: EmptyState(
        icon: rejected ? Icons.cancel_outlined : Icons.hourglass_top_rounded,
        title: rejected ? 'Application not approved' : 'Application under review',
        subtitle: rejected
            ? 'Sorry ${p['name']}, your dealer application for ${p['businessName']} was not approved. ${p['rejectionReason'] ?? 'Contact support for details.'}'
            : "Thanks ${p['name']}! We're verifying ${p['businessName']}. Wholesale access unlocks automatically once you're approved.",
        action: Column(
          children: [
            StatusBadge(p['dealerStatus'] ?? 'pending'),
            const SizedBox(height: 24),
            SizedBox(
              width: 220,
              child: OutlinedButton(onPressed: auth.logout, child: const Text('Sign out')),
            ),
          ],
        ),
      ),
    );
  }
}
