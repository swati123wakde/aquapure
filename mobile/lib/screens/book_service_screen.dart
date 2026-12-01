import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../services/api.dart';
import '../services/order_service.dart';
import '../services/push.dart';
import '../state/auth_controller.dart';
import '../state/products_controller.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'address_picker_screen.dart';

class ServiceType {
  final String key, label;
  final IconData icon;
  const ServiceType(this.key, this.label, this.icon);
}

const serviceTypes = [
  ServiceType('installation', 'Installation', Icons.handyman_outlined),
  ServiceType('repair', 'Repair', Icons.build_outlined),
  ServiceType('filter_change', 'Filter change', Icons.filter_alt_outlined),
  ServiceType('amc', 'AMC / Service', Icons.verified_user_outlined),
];
const slots = ['9 AM – 12 PM', '12 PM – 3 PM', '3 PM – 6 PM'];

class BookServiceScreen extends StatefulWidget {
  const BookServiceScreen({super.key});
  @override
  State<BookServiceScreen> createState() => _BookServiceScreenState();
}

class _BookServiceScreenState extends State<BookServiceScreen> {
  String _type = 'installation', _slot = slots.first;
  int _day = 0;
  String? _addressId;
  final _product = TextEditingController();
  final _notes = TextEditingController();
  bool _busy = false;
  late final List<DateTime> _days = List.generate(7, (i) {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day + i + 1);
  });

  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _submit() async {
    final auth = context.read<AuthController>();
    final addresses = auth.addresses;
    final address = addresses.where((a) => a['id'] == _addressId).firstOrNull ?? (addresses.isEmpty ? null : addresses.last);
    if (_product.text.trim().isEmpty) return _snack('Pick or type your purifier model.');
    if (address == null) return _snack('Add a visit address first.');
    setState(() => _busy = true);
    final nav = Navigator.of(context);
    try {
      final id = await bookService(
        auth: auth,
        type: _type,
        productName: _product.text.trim(),
        date: _days[_day],
        slot: _slot,
        address: address,
        notes: _notes.text.trim(),
      );
      Api.notify('service_booked', id);
      Push.toast('Service booked for ${DateFormat('EEE, d MMM').format(_days[_day])}, $_slot ✅');
      nav.pop();
    } catch (e) {
      _snack('Booking failed: $e');
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final purifiers = context
        .watch<ProductsController>()
        .products
        .where((p) => ['RO Purifiers', 'UV & UF Purifiers', 'Dispensers'].contains(p.category))
        .take(12)
        .toList();
    final addresses = auth.addresses;
    final selectedAddress = _addressId ?? (addresses.isEmpty ? null : addresses.last['id']);

    return Scaffold(
      appBar: AppBar(title: const Text('Book service')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: [
          const SectionTitle('What do you need?'),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 2.1,
            children: [
              for (final t in serviceTypes)
                InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => setState(() => _type = t.key),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    decoration: BoxDecoration(
                      color: _type == t.key ? AppColors.amber : context.cardColor,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: _type == t.key ? AppColors.amber : context.colors.outline),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(t.icon, color: _type == t.key ? Colors.black : context.accentText),
                        const SizedBox(height: 4),
                        Text(
                          t.label,
                          style: TextStyle(fontWeight: FontWeight.w700, color: _type == t.key ? Colors.black : null),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SectionTitle('Your product'),
          SizedBox(
            height: 40,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: purifiers.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) => ChoiceChip(
                label: Text(purifiers[i].shortName),
                selected: _product.text == purifiers[i].name,
                showCheckmark: false,
                labelStyle: TextStyle(
                  color: _product.text == purifiers[i].name ? Colors.black : null,
                  fontWeight: FontWeight.w600,
                ),
                onSelected: (_) => setState(() => _product.text = purifiers[i].name),
              ),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _product,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(hintText: '…or type your model (any brand)'),
          ),
          const SectionTitle('Preferred date'),
          SizedBox(
            height: 84,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _days.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final on = _day == i;
                final d = _days[i];
                return InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => setState(() => _day = i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 64,
                    decoration: BoxDecoration(
                      color: on ? AppColors.amber : context.cardColor,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: on ? AppColors.amber : context.colors.outline),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          DateFormat('EEE').format(d),
                          style: TextStyle(fontSize: 12, color: on ? Colors.black87 : context.muted),
                        ),
                        Text(
                          '${d.day}',
                          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: on ? Colors.black : null),
                        ),
                        Text(
                          DateFormat('MMM').format(d),
                          style: TextStyle(fontSize: 12, color: on ? Colors.black87 : context.muted),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in slots)
                ChoiceChip(
                  label: Text(s),
                  selected: _slot == s,
                  showCheckmark: false,
                  labelStyle: TextStyle(color: _slot == s ? Colors.black : null, fontWeight: FontWeight.w600),
                  onSelected: (_) => setState(() => _slot = s),
                ),
            ],
          ),
          SectionTitle(
            'Visit address',
            trailing: TextButton.icon(
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AddressPickerScreen())),
              icon: const Icon(Icons.add_location_alt_outlined, size: 18),
              label: const Text('New'),
            ),
          ),
          if (addresses.isEmpty) Text('No saved addresses yet.', style: TextStyle(color: context.muted)),
          RadioGroup<String>(
            groupValue: selectedAddress,
            onChanged: (v) => setState(() => _addressId = v),
            child: Column(
              children: [
                for (final a in addresses.reversed)
                  RadioListTile<String>(
                    value: a['id'],
                    contentPadding: EdgeInsets.zero,
                    title: Text('${a['label']}: ${a['line1']}, ${a['city']} ${a['pincode']}', maxLines: 2),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _notes,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Describe the issue (optional)',
              hintText: 'e.g. water tastes salty, leaking from tap',
            ),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: _busy ? null : _submit,
            icon: _busy
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5))
                : const Icon(Icons.event_available),
            label: const Text('Confirm booking'),
          ),
        ],
      ),
    );
  }
}
