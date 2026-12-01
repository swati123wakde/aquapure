import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../services/order_service.dart';
import '../state/auth_controller.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'book_service_screen.dart';

class ServiceScreen extends StatelessWidget {
  const ServiceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = context.watch<AuthController>().uid;
    return Scaffold(
      appBar: AppBar(title: const Text('Service')),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'book',
        backgroundColor: AppColors.amber,
        foregroundColor: Colors.black,
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BookServiceScreen())),
        icon: const Icon(Icons.add),
        label: const Text('Book service', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance.collection('serviceRequests').where('userId', isEqualTo: uid).snapshots(),
        builder: (context, snap) {
          final list = (snap.data?.docs ?? []).map((d) => {'id': d.id, ...d.data()}).toList()
            ..sort((a, b) => (toDate(b['createdAt']) ?? DateTime.now()).compareTo(toDate(a['createdAt']) ?? DateTime.now()));
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
            children: [
              const AmberBanner(
                eyebrow: 'Doorstep service',
                title: 'Book a technician',
                subtitle: 'Installation, repair, filter change & AMC',
                icon: Icons.build_circle_rounded,
              ),
              const SizedBox(height: 8),
              if (!snap.hasData)
                const Padding(
                  padding: EdgeInsets.all(40),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (list.isEmpty)
                const SizedBox(
                  height: 320,
                  child: EmptyState(
                    icon: Icons.event_available_outlined,
                    title: 'No bookings yet',
                    subtitle: 'Your service requests will show up here.',
                  ),
                )
              else
                for (final (i, r) in list.indexed)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: FadeSlideIn(index: i, child: _Ticket(r)),
                  ),
            ],
          );
        },
      ),
    );
  }
}

class _Ticket extends StatelessWidget {
  final Map<String, dynamic> r;
  const _Ticket(this.r);

  @override
  Widget build(BuildContext context) {
    final t = serviceTypes.firstWhere((x) => x.key == r['type'], orElse: () => serviceTypes.first);
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.amber.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(t.icon, color: context.accentText),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${t.label} · ${shortId(r['id'])}', style: const TextStyle(fontWeight: FontWeight.w800)),
                    Text(r['productName'] ?? '', style: TextStyle(color: context.muted, fontSize: 12)),
                  ],
                ),
              ),
              StatusBadge(r['status'] ?? 'open'),
            ],
          ),
          const SizedBox(height: 10),
          Text('📅 ${fmtDate(r['preferredDate'], time: false)} · ${r['slot']}'),
          if (r['technician'] != null && (r['technician'] as String).isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('👷 ${r['technician']}${r['technicianPhone'] != null ? ' · ${r['technicianPhone']}' : ''}'),
            ),
          if ((r['adminNote'] ?? '').toString().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('Note: ${r['adminNote']}', style: TextStyle(color: context.muted)),
            ),
          if (r['status'] == 'open')
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => cancelService(r['id']),
                child: const Text('Cancel booking', style: TextStyle(color: AppColors.danger)),
              ),
            ),
        ],
      ),
    );
  }
}
