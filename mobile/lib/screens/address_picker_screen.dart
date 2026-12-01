import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../state/auth_controller.dart';
import '../theme.dart';

/// Free maps: OpenStreetMap data (CARTO tiles, dark/light to match the theme) + Nominatim
/// geocoding + device GPS. No API key or credit card needed.
class AddressPickerScreen extends StatefulWidget {
  const AddressPickerScreen({super.key});
  @override
  State<AddressPickerScreen> createState() => _AddressPickerScreenState();
}

class _AddressPickerScreenState extends State<AddressPickerScreen> {
  static const _ua = {'User-Agent': 'AquaPureStore/1.0 (flutter assignment demo)', 'Accept-Language': 'en'};
  final _map = MapController();
  LatLng _center = const LatLng(12.9716, 77.5946); // Bengaluru
  Timer? _debounce;
  bool _geo = false;
  String _label = 'Home';
  final _c = {
    for (final k in ['line1', 'line2', 'city', 'state', 'pincode', 'name', 'phone', 'search']) k: TextEditingController(),
  };

  @override
  void initState() {
    super.initState();
    final p = context.read<AuthController>().profile ?? {};
    _c['name']!.text = p['name'] ?? '';
    _c['phone']!.text = p['phone'] ?? '';
    WidgetsBinding.instance.addPostFrameCallback((_) => _reverse(_center));
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  // Nominatim allows ~1 request/second → debounce while the user pans.
  void _onMove(MapCamera camera, bool hasGesture) {
    _center = camera.center;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 900), () => _reverse(_center));
    setState(() {});
  }

  Future<void> _reverse(LatLng p) async {
    setState(() => _geo = true);
    try {
      final res = await http.get(
        Uri.parse(
          'https://nominatim.openstreetmap.org/reverse?format=jsonv2&addressdetails=1&lat=${p.latitude}&lon=${p.longitude}',
        ),
        headers: _ua,
      );
      final a = Map<String, dynamic>.from(jsonDecode(res.body)['address'] ?? {});
      final road = [a['house_number'], a['road'] ?? a['pedestrian']].where((e) => e != null).join(' ');
      setState(() {
        _c['line1']!.text = road.isNotEmpty ? road : (a['neighbourhood'] ?? _c['line1']!.text);
        _c['line2']!.text = a['suburb'] ?? a['neighbourhood'] ?? a['quarter'] ?? '';
        _c['city']!.text = a['city'] ?? a['town'] ?? a['village'] ?? a['county'] ?? '';
        _c['state']!.text = a['state'] ?? '';
        _c['pincode']!.text = a['postcode'] ?? '';
      });
    } catch (_) {
      // user can type manually
    }
    if (mounted) setState(() => _geo = false);
  }

  Future<void> _myLocation() async {
    if (!await Geolocator.isLocationServiceEnabled()) return _snack('Turn on location services.');
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
    if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
      return _snack('Location permission denied — move the map to your address instead.');
    }
    setState(() => _geo = true);
    try {
      final pos = await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(accuracy: LocationAccuracy.high));
      _center = LatLng(pos.latitude, pos.longitude);
      _map.move(_center, 17);
      await _reverse(_center);
    } catch (e) {
      _snack('Could not get location: $e');
      if (mounted) setState(() => _geo = false);
    }
  }

  Future<void> _search() async {
    final q = _c['search']!.text.trim();
    if (q.isEmpty) return;
    FocusScope.of(context).unfocus();
    try {
      final res = await http.get(
        Uri.parse('https://nominatim.openstreetmap.org/search?format=jsonv2&limit=1&countrycodes=in&q=${Uri.encodeComponent(q)}'),
        headers: _ua,
      );
      final hits = jsonDecode(res.body) as List;
      if (hits.isEmpty) return _snack('Not found — try a nearby landmark or area.');
      _center = LatLng(double.parse(hits.first['lat']), double.parse(hits.first['lon']));
      _map.move(_center, 16);
      await _reverse(_center);
    } catch (_) {
      _snack('Search failed — check your internet connection.');
    }
  }

  Future<void> _save() async {
    String v(String k) => _c[k]!.text.trim();
    if (v('line1').isEmpty || v('city').isEmpty || !RegExp(r'^\d{6}$').hasMatch(v('pincode'))) {
      return _snack('Please fill house/street, city and a 6-digit pincode.');
    }
    final nav = Navigator.of(context);
    await context.read<AuthController>().addAddress({
      'id': DateTime.now().millisecondsSinceEpoch.toRadixString(36),
      'label': _label,
      'name': v('name'),
      'phone': v('phone'),
      'line1': v('line1'),
      'line2': v('line2'),
      'city': v('city'),
      'state': v('state'),
      'pincode': v('pincode'),
      'lat': _center.latitude,
      'lng': _center.longitude,
    });
    nav.pop();
  }

  Widget _field(String k, String label, {TextInputType? type, int? max}) => TextField(
    controller: _c[k],
    keyboardType: type,
    maxLength: max,
    decoration: InputDecoration(labelText: label, counterText: ''),
  );

  @override
  Widget build(BuildContext context) {
    final tiles = context.isDark
        ? 'https://{s}.basemaps.cartocdn.com/dark_all/{z}/{x}/{y}{r}.png'
        : 'https://{s}.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}{r}.png';
    return Scaffold(
      appBar: AppBar(title: const Text('Pick address')),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          SizedBox(
            height: 320,
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _map,
                  options: MapOptions(initialCenter: _center, initialZoom: 16, onPositionChanged: _onMove),
                  children: [
                    TileLayer(
                      urlTemplate: tiles,
                      subdomains: const ['a', 'b', 'c', 'd'],
                      retinaMode: RetinaMode.isHighDensity(context),
                      userAgentPackageName: 'com.aquapure.store',
                    ),
                    const RichAttributionWidget(attributions: [TextSourceAttribution('© OpenStreetMap contributors © CARTO')]),
                  ],
                ),
                // Fixed centre pin — move the map under it.
                const IgnorePointer(
                  child: Center(
                    child: Padding(
                      padding: EdgeInsets.only(bottom: 40),
                      child: Icon(Icons.location_on_rounded, size: 46, color: AppColors.amber, shadows: [Shadow(blurRadius: 8)]),
                    ),
                  ),
                ),
                Positioned(
                  right: 12,
                  bottom: 12,
                  child: FloatingActionButton.extended(
                    heroTag: 'loc',
                    backgroundColor: AppColors.amber,
                    foregroundColor: Colors.black,
                    onPressed: _myLocation,
                    icon: const Icon(Icons.my_location_rounded),
                    label: const Text('Use my location'),
                  ),
                ),
                if (_geo)
                  const Positioned(
                    top: 12,
                    right: 12,
                    child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5)),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _c['search'],
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _search(),
                  decoration: InputDecoration(
                    hintText: 'Search area, landmark…',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: IconButton(icon: const Icon(Icons.arrow_forward_rounded), onPressed: _search),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Move the map so the pin is on your door — the address fills in automatically.\n'
                  '📍 ${_center.latitude.toStringAsFixed(5)}, ${_center.longitude.toStringAsFixed(5)}',
                  style: TextStyle(color: context.muted, fontSize: 12),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final l in ['Home', 'Work', 'Other'])
                      ChoiceChip(
                        label: Text(l),
                        selected: _label == l,
                        showCheckmark: false,
                        labelStyle: TextStyle(color: _label == l ? Colors.black : null, fontWeight: FontWeight.w700),
                        onSelected: (_) => setState(() => _label = l),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                _field('line1', 'House / flat, street'),
                const SizedBox(height: 12),
                _field('line2', 'Area / locality'),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(child: _field('city', 'City')),
                    const SizedBox(width: 10),
                    Expanded(child: _field('pincode', 'Pincode', type: TextInputType.number, max: 6)),
                  ],
                ),
                const SizedBox(height: 12),
                _field('state', 'State'),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(child: _field('name', 'Contact name')),
                    const SizedBox(width: 10),
                    Expanded(child: _field('phone', 'Phone', type: TextInputType.phone)),
                  ],
                ),
                const SizedBox(height: 18),
                FilledButton.icon(onPressed: _save, icon: const Icon(Icons.check_rounded), label: const Text('Save address')),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
