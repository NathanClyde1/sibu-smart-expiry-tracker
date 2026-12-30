import 'package:flutter/material.dart';

import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/widgets/surface_card.dart';

class RecyclingCenter {
  final String name;
  final String address;
  final LatLng location;
  final List<String> acceptedMaterials;
  final String? operatingHours;

  const RecyclingCenter({
    required this.name,
    required this.address,
    required this.location,
    this.acceptedMaterials = const [],
    this.operatingHours,
  });
}

class CompostingShop {
  final String? id;
  final String name;
  final String? address;
  final double? latitude;
  final double? longitude;
  final String shopType;
  final String? operatingHours;
  final bool isVerified;

  const CompostingShop({
    required this.id,
    required this.name,
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.shopType,
    required this.operatingHours,
    required this.isVerified,
  });

  LatLng? get location {
    final lat = latitude;
    final lon = longitude;
    if (lat == null || lon == null) return null;
    return LatLng(lat, lon);
  }
}

/// An item category with its council-advised disposal route, maintained in
/// the `item_categories` directory (public read, no login needed).
class DisposalCategory {
  final String name;

  /// One of: recycle, compost, general, special.
  final String method;
  final String? description;

  const DisposalCategory({
    required this.name,
    required this.method,
    this.description,
  });
}

String disposalMethodLabel(String method) {
  switch (method) {
    case 'recycle':
      return 'Recycle it';
    case 'compost':
      return 'Compost it';
    case 'special':
      return 'Special disposal';
    case 'general':
    default:
      return 'General waste';
  }
}

IconData disposalMethodIcon(String method) {
  switch (method) {
    case 'recycle':
      return Icons.recycling;
    case 'compost':
      return Icons.compost;
    case 'special':
      return Icons.warning_amber_rounded;
    case 'general':
    default:
      return Icons.delete_outline_rounded;
  }
}

List<String> disposalMethodTips(String method) {
  switch (method) {
    case 'recycle':
      return const [
        'Rinse and dry the item so it does not spoil the rest of the load.',
        'Check the accepted materials of the nearest recycling centre on the map above.',
        'Flatten boxes and cans to save space on the way there.',
      ];
    case 'compost':
      return const [
        'Fruit and vegetable scraps, coffee grounds and eggshells all compost well.',
        'Avoid meat, dairy and oily food in a home bin — they attract pests.',
        'See the composting guide below, or buy supplies from a nearby hardware shop or nursery.',
      ];
    case 'special':
      return const [
        'Batteries, electronics, chemicals and medicine must not go into household bins.',
        'Ask the nearest recycling centre whether they accept this item, or check with Sibu council.',
        'Never pour chemicals into drains or onto the ground.',
      ];
    case 'general':
    default:
      return const [
        'Bag it securely and place it in the household waste bin.',
        'Still edible? Offer it to neighbours or a community fridge before throwing it out.',
      ];
  }
}

class MapDisposalScreen extends StatefulWidget {
  const MapDisposalScreen({super.key});

  @override
  State<MapDisposalScreen> createState() => _MapDisposalScreenState();
}

class _MapDisposalScreenState extends State<MapDisposalScreen> {
  // Keep this list available for local fallback data if it is added later.
  static const List<RecyclingCenter> _fallbackCenters = [];

  final MapController _mapController = MapController();
  late Future<List<RecyclingCenter>> _centersFuture;
  late Future<List<CompostingShop>> _shopsFuture;
  late Future<List<DisposalCategory>> _categoriesFuture;
  LatLng? _userLocation;
  bool _mapReady = false;
  String? _shopFilter;
  String? _selectedCategory;

  @override
  void initState() {
    super.initState();
    _centersFuture = _fetchRecyclingCenters();
    _shopsFuture = _fetchCompostingShops();
    _categoriesFuture = _fetchDisposalCategories();
    _locateUser(moveMap: true, showErrors: false, onlyMoveNearSibu: true);
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  // Fetch recycling centers dynamically from Supabase
  Future<List<RecyclingCenter>> _fetchRecyclingCenters() async {
    try {
      final response = await Supabase.instance.client
          .from('recycling_centers')
          .select(
            'name, address, latitude, longitude, accepted_materials, operating_hours',
          )
          .eq('is_verified', true)
          .order('name');

      return response
          .map<RecyclingCenter?>((data) {
            final latitude = data['latitude'];
            final longitude = data['longitude'];
            if (latitude is! num || longitude is! num) return null;

            return RecyclingCenter(
              name: data['name'] as String? ?? 'Recycling Center',
              address: data['address'] as String? ?? 'Sibu, Sarawak',
              location: LatLng(latitude.toDouble(), longitude.toDouble()),
              acceptedMaterials:
                  (data['accepted_materials'] as List<dynamic>? ?? [])
                      .whereType<String>()
                      .toList(),
              operatingHours: data['operating_hours'] as String? ?? '',
            );
          })
          .whereType<RecyclingCenter>()
          .toList();
    } catch (e) {
      // Surface the query error when no fallback data is available.
      if (_fallbackCenters.isEmpty) rethrow;
      return _fallbackCenters;
    }
  }

  Future<List<CompostingShop>> _fetchCompostingShops() async {
    try {
      // Expected backend columns: id, name, address, latitude, longitude,
      // shop_type (Hardware or Nursery), operating_hours, and is_verified.
      final rows = await Supabase.instance.client
          .from('composting_shops')
          .select(
            'id, name, address, latitude, longitude, shop_type, operating_hours, is_verified',
          )
          .eq('is_verified', true)
          .order('name');

      return rows.map((row) {
        final latitude = row['latitude'];
        final longitude = row['longitude'];
        return CompostingShop(
          id: row['id']?.toString(),
          name: row['name'] as String? ?? 'Composting shop',
          address: row['address'] as String?,
          latitude: latitude is num ? latitude.toDouble() : null,
          longitude: longitude is num ? longitude.toDouble() : null,
          shopType: row['shop_type'] as String? ?? '',
          operatingHours: row['operating_hours'] as String?,
          isVerified: row['is_verified'] as bool? ?? false,
        );
      }).toList();
    } catch (e) {
      debugPrint('Failed to load composting shops: $e');
      return [];
    }
  }

  Future<List<DisposalCategory>> _fetchDisposalCategories() async {
    final rows = await Supabase.instance.client
        .from('item_categories')
        .select('name, disposal_method, description')
        .order('sort_order')
        .order('name');

    return rows
        .map<DisposalCategory?>((row) {
          final name = row['name'] as String?;
          final method = row['disposal_method'] as String?;
          if (name == null || method == null) return null;
          return DisposalCategory(
            name: name,
            method: method,
            description: row['description'] as String?,
          );
        })
        .whereType<DisposalCategory>()
        .toList();
  }

  // Get the device's GPS position
  bool _isNearSibu(LatLng location) {
    return Geolocator.distanceBetween(
          location.latitude,
          location.longitude,
          2.3023,
          111.8347,
        ) <=
        80000;
  }

  Future<void> _locateUser({
    bool moveMap = false,
    bool showErrors = true,
    bool onlyMoveNearSibu = false,
  }) async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw 'Turn on location services.';
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw 'Location permission was not granted.';
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
      if (!mounted) return;
      final location = LatLng(position.latitude, position.longitude);
      setState(() => _userLocation = location);
      if (moveMap &&
          _mapReady &&
          (!onlyMoveNearSibu || _isNearSibu(location))) {
        _mapController.move(location, 14);
      }
    } catch (e) {
      // Stay quiet on first load; report only when the user taps the button
      if (moveMap && showErrors) {
        _showMessage('Could not get your location: $e');
      }
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openExternal(Uri uri) async {
    try {
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        _showMessage('Could not open maps.');
      }
    } catch (e) {
      _showMessage('Failed to open maps: $e');
    }
  }

  // Launch external map application for navigation
  Future<void> _launchNavigation(double lat, double lng) {
    return _openExternal(
      Uri.parse(
        'https://www.google.com/maps/dir/?api=1&destination=$lat,$lng&travelmode=driving',
      ),
    );
  }

  double? _distanceTo(RecyclingCenter center) {
    final user = _userLocation;
    if (user == null) return null;
    return Geolocator.distanceBetween(
      user.latitude,
      user.longitude,
      center.location.latitude,
      center.location.longitude,
    );
  }

  String _distanceLabel(RecyclingCenter center) {
    final metres = _distanceTo(center);
    if (metres == null) return center.address;
    return '${(metres / 1000).toStringAsFixed(1)} km away (straight line) · ${center.address}';
  }

  String? _shopDistanceLabel(CompostingShop shop) {
    final user = _userLocation;
    final loc = shop.location;
    if (user == null || loc == null) return null;
    final metres = Geolocator.distanceBetween(
      user.latitude,
      user.longitude,
      loc.latitude,
      loc.longitude,
    );
    return '${(metres / 1000).toStringAsFixed(1)} km away';
  }

  void _showCenterDetails(RecyclingCenter center) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.75,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                center.name,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _distanceLabel(center),
                style: const TextStyle(color: Colors.grey),
              ),
              if (center.operatingHours?.trim().isNotEmpty == true) ...[
                const SizedBox(height: 8),
                Text('Operating hours: ${center.operatingHours}'),
              ],
              const SizedBox(height: 8),
              SelectableText(
                'GPS Coordinates:\n'
                'Latitude: ${center.location.latitude}\n'
                'Longitude: ${center.location.longitude}',
                style: const TextStyle(fontSize: 13, color: Colors.blueGrey),
              ),
              if (center.acceptedMaterials.isNotEmpty) ...[
                const SizedBox(height: 12),
                const Text(
                  'Accepted materials',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: center.acceptedMaterials
                      .map((material) => Chip(label: Text(material)))
                      .toList(),
                ),
              ],
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1F7A52),
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    _launchNavigation(
                      center.location.latitude,
                      center.location.longitude,
                    );
                  },
                  icon: const Icon(Icons.navigation),
                  label: const Text('Navigate'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showShopDetails(CompostingShop shop) {
    final location = shop.location;
    if (location == null) return;
    final operatingHours = shop.operatingHours?.trim();
    final operatingHoursLabel = operatingHours == null || operatingHours.isEmpty
        ? 'Not available'
        : operatingHours;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.75,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                shop.name,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(shop.shopType),
              const SizedBox(height: 8),
              Text(
                shop.address?.trim().isNotEmpty == true
                    ? shop.address!
                    : 'Address not available',
              ),
              const SizedBox(height: 8),
              Text('Operating hours: $operatingHoursLabel'),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1F7A52),
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    _launchNavigation(location.latitude, location.longitude);
                  },
                  icon: const Icon(Icons.navigation),
                  label: const Text('Navigate'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _shopFilterChip(String? filter, IconData icon, String label) {
    final selected = _shopFilter == filter;
    return FilledButton.tonalIcon(
      onPressed: () => setState(() => _shopFilter = filter),
      icon: Icon(icon, size: 16),
      label: Text(
        label,
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
      ),
      style: FilledButton.styleFrom(
        backgroundColor: selected
            ? const Color(0xFF1F7A52)
            : const Color(0xFFE9F2EC),
        foregroundColor: selected ? Colors.white : const Color(0xFF1F7A52),
        padding: const EdgeInsets.symmetric(vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      ),
    );
  }

  Widget _buildMap(List<RecyclingCenter> centers, List<CompostingShop> shops) {
    final visibleShops = _shopFilter == null
        ? shops
        : shops.where((shop) => shop.shopType == _shopFilter).toList();
    return SizedBox(
      height: 320,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          children: [
            FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: LatLng(2.3023, 111.8347), // Sibu Center
                initialZoom: 12.5,
                onMapReady: () {
                  _mapReady = true;
                  final location = _userLocation;
                  if (location != null && _isNearSibu(location)) {
                    _mapController.move(location, 14);
                  }
                },
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.example.smart_expiry_guide',
                  errorTileCallback: (tile, error, stackTrace) {
                    debugPrint(
                      'OpenStreetMap tile failed '
                      '(z=${tile.coordinates.z}, '
                      'x=${tile.coordinates.x}, y=${tile.coordinates.y}): '
                      '$error',
                    );
                    if (stackTrace != null)
                      debugPrintStack(stackTrace: stackTrace);
                  },
                ),
                MarkerLayer(
                  markers: [
                    ...centers.map((center) {
                      return Marker(
                        point: center.location,
                        width: 40,
                        height: 40,
                        // Keep the tip of the pin on the exact coordinate
                        alignment: Alignment.bottomCenter,
                        child: GestureDetector(
                          // Show bottom sheet details when tapping a marker
                          onTap: () => _showCenterDetails(center),
                          child: const Icon(
                            Icons.location_on,
                            color: Colors.red,
                            size: 40,
                          ),
                        ),
                      );
                    }),
                    ...visibleShops.where((shop) => shop.location != null).map((
                      shop,
                    ) {
                      final location = shop.location!;
                      final isHardware = shop.shopType == 'Hardware';
                      return Marker(
                        point: location,
                        width: 42,
                        height: 48,
                        alignment: Alignment.center,
                        child: GestureDetector(
                          onTap: () => _showShopDetails(shop),
                          child: Tooltip(
                            message: '${shop.name} · ${shop.shopType}',
                            child: Icon(
                              isHardware ? Icons.hardware : Icons.local_florist,
                              color: isHardware
                                  ? Colors.deepOrange
                                  : Colors.purple,
                              size: 34,
                            ),
                          ),
                        ),
                      );
                    }),
                    if (_userLocation != null)
                      Marker(
                        point: _userLocation!,
                        width: 24,
                        height: 24,
                        child: const Icon(
                          Icons.my_location,
                          color: Colors.blue,
                          size: 24,
                        ),
                      ),
                  ],
                ),
                const RichAttributionWidget(
                  alignment: AttributionAlignment.bottomLeft,
                  attributions: [
                    TextSourceAttribution('OpenStreetMap contributors'),
                  ],
                ),
              ],
            ),
            Positioned(
              right: 8,
              bottom: 8,
              child: FloatingActionButton.small(
                heroTag: 'map_my_location',
                tooltip: 'My location',
                onPressed: () => _locateUser(moveMap: true),
                child: const Icon(Icons.gps_fixed),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDisposalSuggestionCard() {
    return FutureBuilder<List<DisposalCategory>>(
      future: _categoriesFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SurfaceCard(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: LinearProgressIndicator(color: Color(0xFF1F7A52)),
            ),
          );
        }
        if (snapshot.hasError) {
          return const SurfaceCard(
            child: Text(
              'Disposal advice could not be loaded. Please try again later.',
              style: TextStyle(color: Colors.redAccent),
            ),
          );
        }

        final categories = snapshot.data ?? const <DisposalCategory>[];
        if (categories.isEmpty) return const SizedBox.shrink();

        DisposalCategory? selected;
        for (final category in categories) {
          if (category.name == _selectedCategory) {
            selected = category;
            break;
          }
        }

        return SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'What should I do with…?',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              const Text(
                'Pick an item to see how it should be disposed of in Sibu.',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: Color(0xFF5D6F66),
                ),
              ),
              const SizedBox(height: 12),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 1.05,
                ),
                itemCount: categories.length,
                itemBuilder: (context, index) {
                  final category = categories[index];
                  final isSelected = category.name == _selectedCategory;
                  return InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => setState(() {
                      _selectedCategory = isSelected ? null : category.name;
                    }),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 120),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? const Color(0xFF1F7A52)
                            : Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected
                              ? const Color(0xFF1F7A52)
                              : const Color(0xFFDFE7E2),
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            _iconForCategoryName(
                              category.name,
                              category.method,
                            ),
                            size: 22,
                            color: isSelected
                                ? Colors.white
                                : const Color(0xFF1F7A52),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            category.name,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              height: 1.2,
                              color: isSelected
                                  ? Colors.white
                                  : const Color(0xFF20352A),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              if (selected != null) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1F7A52),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: Colors.white.withAlpha(31),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              disposalMethodIcon(selected.method),
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              disposalMethodLabel(selected.method),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (selected.description != null &&
                          selected.description!.trim().isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          selected.description!,
                          style: const TextStyle(
                            fontSize: 13,
                            height: 1.4,
                            color: Color(0xFFC8EBD3),
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      ...disposalMethodTips(selected.method).map(
                        (tip) => Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                '• ',
                                style: TextStyle(color: Color(0xFFC8EBD3)),
                              ),
                              Expanded(
                                child: Text(
                                  tip,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    height: 1.4,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  IconData _iconForCategoryName(String name, String method) {
    final n = name.toLowerCase();
    if (n.contains('veg') || n.contains('fruit') || n.contains('cooked')) {
      return Icons.eco_outlined;
    }
    if (n.contains('oil')) return Icons.water_drop_outlined;
    if (n.contains('battery')) return Icons.battery_full_outlined;
    if (n.contains('e-waste') || n.contains('electronic')) {
      return Icons.devices_outlined;
    }
    if (n.contains('paper') || n.contains('cardboard')) {
      return Icons.article_outlined;
    }
    if (n.contains('glass')) return Icons.local_drink_outlined;
    if (n.contains('textile') || n.contains('cloth')) {
      return Icons.checkroom_outlined;
    }
    if (n.contains('styrofoam') || n.contains('plastic')) {
      return Icons.takeout_dining_outlined;
    }
    if (n.contains('aluminium') || n.contains('metal')) {
      return Icons.recycling;
    }
    return disposalMethodIcon(method);
  }

  Future<void> _refreshDirectory() async {
    final centersFuture = _fetchRecyclingCenters();
    final shopsFuture = _fetchCompostingShops();
    final categoriesFuture = _fetchDisposalCategories();
    setState(() {
      _centersFuture = centersFuture;
      _shopsFuture = shopsFuture;
      _categoriesFuture = categoriesFuture;
    });
    try {
      await Future.wait([centersFuture, shopsFuture, categoriesFuture]);
    } catch (_) {
      // Errors are surfaced by the FutureBuilders below.
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('Disposal guide'),
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        actions: [
          IconButton(
            tooltip: 'Refresh locations',
            onPressed: _refreshDirectory,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: FutureBuilder<List<RecyclingCenter>>(
        future: _centersFuture,
        builder: (context, snapshot) {
          // Show a loading spinner while fetching data from Supabase
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: Color(0xFF1F7A52)),
            );
          }

          final centers = [...?snapshot.data];
          if (_userLocation != null) {
            centers.sort((a, b) => _distanceTo(a)!.compareTo(_distanceTo(b)!));
          }

          return RefreshIndicator(
            color: const Color(0xFF1F7A52),
            onRefresh: _refreshDirectory,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              children: [
                FutureBuilder<List<CompostingShop>>(
                  future: _shopsFuture,
                  builder: (context, shopSnapshot) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (shopSnapshot.connectionState ==
                          ConnectionState.waiting)
                        const LinearProgressIndicator(color: Color(0xFF1F7A52)),
                      _buildMap(
                        centers,
                        shopSnapshot.data ?? const <CompostingShop>[],
                      ),
                      if (shopSnapshot.hasError)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Composting shops could not be loaded. Please try again later.',
                                style: TextStyle(color: Colors.redAccent),
                              ),
                              TextButton(
                                onPressed: () => setState(() {
                                  _shopsFuture = _fetchCompostingShops();
                                }),
                                child: const Text('Retry shop loading'),
                              ),
                            ],
                          ),
                        )
                      else if (shopSnapshot.connectionState ==
                              ConnectionState.done &&
                          (shopSnapshot.data?.isEmpty ?? true))
                        const Padding(
                          padding: EdgeInsets.only(top: 8),
                          child: Text(
                            'No verified composting shops are listed yet.',
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (snapshot.hasError) ...[
                  Text(
                    'Could not load verified recycling centres: ${snapshot.error}',
                  ),
                  TextButton(
                    onPressed: () => setState(() {
                      _centersFuture = _fetchRecyclingCenters();
                    }),
                    child: const Text('Try again'),
                  ),
                ] else if (centers.isEmpty)
                  const Text('No verified recycling centres found yet.')
                else
                  SurfaceCard(
                    child: Column(
                      children: centers.map((center) {
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(
                            Icons.recycling,
                            color: Color(0xFF1F7A52),
                          ),
                          title: Text(center.name),
                          subtitle: Text(_distanceLabel(center)),
                          onTap: () => _showCenterDetails(center),
                        );
                      }).toList(),
                    ),
                  ),
                const SizedBox(height: 16),
                FutureBuilder<List<CompostingShop>>(
                  future: _shopsFuture,
                  builder: (context, shopSnapshot) {
                    final allShops =
                        shopSnapshot.data ?? const <CompostingShop>[];
                    final visible = _shopFilter == null
                        ? allShops
                        : allShops
                              .where((s) => s.shopType == _shopFilter)
                              .toList();
                    return SurfaceCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Composting supplies nearby',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Browse verified hardware shops and nurseries listed in the directory.',
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.4,
                              color: Color(0xFF5D6F66),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: _shopFilterChip(
                                  null,
                                  Icons.map_outlined,
                                  'All shops',
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _shopFilterChip(
                                  'Hardware',
                                  Icons.hardware_outlined,
                                  'Hardware',
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _shopFilterChip(
                                  'Nursery',
                                  Icons.local_florist_outlined,
                                  'Nurseries',
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          if (shopSnapshot.connectionState ==
                              ConnectionState.waiting)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 12),
                              child: LinearProgressIndicator(
                                color: Color(0xFF1F7A52),
                              ),
                            )
                          else if (visible.isEmpty)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 12),
                              child: Text(
                                'No verified shops match this filter yet.',
                              ),
                            )
                          else
                            ...visible.map((shop) {
                              final isHardware = shop.shopType == 'Hardware';
                              final distance = _shopDistanceLabel(shop);
                              return ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: CircleAvatar(
                                  backgroundColor: isHardware
                                      ? const Color(0xFFFFF0E6)
                                      : const Color(0xFFE9F2EC),
                                  child: Icon(
                                    isHardware
                                        ? Icons.hardware_outlined
                                        : Icons.local_florist_outlined,
                                    size: 20,
                                    color: isHardware
                                        ? Colors.deepOrange
                                        : const Color(0xFF1F7A52),
                                  ),
                                ),
                                title: Text(
                                  shop.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                subtitle: Text(
                                  [
                                    if (shop.address?.isNotEmpty == true)
                                      shop.address!,
                                    if (distance != null) distance,
                                  ].join(' · '),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    height: 1.4,
                                  ),
                                ),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: () => _showShopDetails(shop),
                              );
                            }),
                        ],
                      ),
                    );
                  },
                ),
                const SizedBox(height: 16),
                _buildDisposalSuggestionCard(),
                const SizedBox(height: 16),
                // Upgraded: Interactive Home Composting Guide Card
                SurfaceCard(
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Container(
                      width: 40,
                      height: 40,
                      decoration: const BoxDecoration(
                        color: Color(0xFFC8EBD3),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.eco_outlined,
                        size: 20,
                        color: Color(0xFF1F7A52),
                      ),
                    ),
                    title: const Text(
                      'Interactive Composting Guide',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF20352A),
                      ),
                    ),
                    subtitle: const Padding(
                      padding: EdgeInsets.only(top: 4.0),
                      child: Text(
                        'Tap to learn how to manage Sibu organic waste at home.',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFF5D6F66),
                        ),
                      ),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const CompostingGuideScreen(),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// A short, visual guide to starting and caring for a home compost bin.
class CompostingGuideScreen extends StatefulWidget {
  const CompostingGuideScreen({super.key});

  @override
  State<CompostingGuideScreen> createState() => _CompostingGuideScreenState();
}

class _CompostingGuideScreenState extends State<CompostingGuideScreen> {
  static const _steps = [
    (
      title: 'Prepare a Compost Bin',
      description:
          'Choose a bin with air holes and drainage. Place it somewhere '
          'sheltered and easy to reach.',
      icon: Icons.inventory_2_outlined,
      color: Color(0xFF4F7C55),
    ),
    (
      title: 'Add Brown and Green Materials',
      description:
          'Layer dry browns with fresh greens. Cover each new layer of food scraps with browns.',
      icon: Icons.layers_outlined,
      color: Color(0xFF9A6B3F),
    ),
    (
      title: 'Maintain Proper Moisture',
      description:
          'Keep the contents as damp as a wrung-out sponge. Add a little '
          'water if dry, or browns if soggy.',
      icon: Icons.water_drop_outlined,
      color: Color(0xFF4C8A9B),
    ),
    (
      title: 'Turn the Compost Regularly',
      description:
          'Mix the materials about once a week to let air in and help '
          'everything break down evenly.',
      icon: Icons.sync,
      color: Color(0xFF6E8B42),
    ),
  ];

  static const _quiz = [
    ('Banana peel', true),
    ('Dry leaves', false),
    ('Vegetable scraps', true),
    ('Shredded paper', false),
  ];

  static const _forest = Color(0xFF1F6B45);
  static const _sage = Color(0xFFEAF3E9);
  static const _cream = Color(0xFFF8F6EF);
  static const _ink = Color(0xFF24352A);

  final PageController _controller = PageController();
  final Map<int, bool> _answers = {};
  int _page = 0;

  int get _section => _page == 0 ? 1 : (_page == 1 ? 2 : (_page <= 5 ? 3 : 4));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _goTo(int page) {
    _controller.animateToPage(
      page,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeInOut,
    );
  }

  Widget _sectionHeading(String eyebrow, String title, String subtitle) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            eyebrow.toUpperCase(),
            style: const TextStyle(
              color: _forest,
              fontSize: 12,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            title,
            style: const TextStyle(
              color: _ink,
              fontSize: 25,
              height: 1.15,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            style: const TextStyle(color: Color(0xFF5C6B60), height: 1.45),
          ),
        ],
      ),
    );
  }

  Widget _card({required Widget child, Color color = Colors.white}) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: color,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: Color(0xFFE3E9E1)),
      ),
      child: child,
    );
  }

  Widget _buildIntroduction() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionHeading(
            'Home composting · Section 1 of 4',
            'Turn scraps into something good.',
            'A simple way to return food and garden scraps to the soil at home.',
          ),
          Container(
            height: 205,
            decoration: BoxDecoration(
              color: _sage,
              borderRadius: BorderRadius.circular(28),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned(
                  left: 35,
                  top: 28,
                  child: Icon(
                    Icons.eco,
                    size: 44,
                    color: Colors.green.shade700,
                  ),
                ),
                Positioned(
                  right: 36,
                  top: 38,
                  child: Icon(
                    Icons.grass,
                    size: 42,
                    color: Colors.green.shade600,
                  ),
                ),
                Positioned(
                  left: 58,
                  bottom: 26,
                  child: Icon(
                    Icons.spa,
                    size: 38,
                    color: Colors.green.shade800,
                  ),
                ),
                Container(
                  width: 118,
                  height: 118,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.85),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.eco, size: 76, color: _forest),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          _card(
            color: _cream,
            child: const Padding(
              padding: EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'What is home composting?',
                    style: TextStyle(
                      fontSize: 17,
                      color: _ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'It is the natural process of turning everyday food scraps '
                    'and garden materials into a dark, soil-like compost.',
                    style: TextStyle(height: 1.5, color: Color(0xFF536257)),
                  ),
                  SizedBox(height: 14),
                  Text(
                    'Why compost at home?',
                    style: TextStyle(
                      fontSize: 16,
                      color: _ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(height: 6),
                  Text(
                    'You can reduce household food waste, make a useful soil '
                    'improver, and give plants a healthy start.',
                    style: TextStyle(height: 1.5, color: Color(0xFF536257)),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),
          FilledButton.icon(
            onPressed: () => _goTo(1),
            icon: const Icon(Icons.play_arrow_rounded),
            label: const Text('Start Guide'),
            style: FilledButton.styleFrom(
              backgroundColor: _forest,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
              textStyle: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _materialCard({
    required String title,
    required String nutrient,
    required IconData icon,
    required Color color,
    required List<String> items,
  }) {
    return _card(
      color: color.withValues(alpha: 0.10),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: color.withValues(alpha: 0.16),
                  foregroundColor: color,
                  child: Icon(icon),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: _ink,
                        ),
                      ),
                      Text(
                        nutrient,
                        style: TextStyle(
                          fontSize: 12,
                          color: color,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            for (final item in items)
              Padding(
                padding: const EdgeInsets.only(top: 7),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.check_circle, size: 18, color: color),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        item,
                        style: const TextStyle(color: _ink, height: 1.3),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildMaterials() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionHeading(
            'Section 2 of 4',
            'Choose your materials.',
            'A healthy mix of greens and browns gives compost the balance it needs.',
          ),
          _materialCard(
            title: 'Green materials',
            nutrient: 'NITROGEN · FRESH AND MOIST',
            icon: Icons.eco,
            color: const Color(0xFF398453),
            items: const [
              'Fruit and vegetable scraps',
              'Coffee grounds',
              'Fresh grass clippings',
            ],
          ),
          _materialCard(
            title: 'Brown materials',
            nutrient: 'CARBON · DRY AND CRUMBLY',
            icon: Icons.park_outlined,
            color: const Color(0xFF9A6B3F),
            items: const [
              'Dry leaves',
              'Cardboard',
              'Small twigs',
              'Shredded paper',
            ],
          ),
          _card(
            color: const Color(0xFFFFF4E9),
            child: const Padding(
              padding: EdgeInsets.all(18),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.do_not_disturb_alt, color: Color(0xFFB45A3C)),
                  SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Leave these out',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: _ink,
                          ),
                        ),
                        SizedBox(height: 6),
                        Text(
                          'Meat, dairy products and oily food can attract pests '
                          'and create unpleasant smells.',
                          style: TextStyle(
                            height: 1.45,
                            color: Color(0xFF5C514A),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepPage(int index) {
    final step = _steps[index];
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionHeading(
            'Section 3 of 4 · Step ' + (index + 1).toString() + ' of 4',
            step.title,
            'Build a simple routine, one small action at a time.',
          ),
          Container(
            height: 190,
            decoration: BoxDecoration(
              color: step.color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Icon(step.icon, size: 88, color: step.color),
          ),
          const SizedBox(height: 18),
          _card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                step.description,
                style: const TextStyle(fontSize: 16, height: 1.55, color: _ink),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              for (var i = 0; i < _steps.length; i++) ...[
                Expanded(
                  child: Container(
                    height: 5,
                    decoration: BoxDecoration(
                      color: i <= index ? _forest : const Color(0xFFE0E7DE),
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
                if (i != _steps.length - 1) const SizedBox(width: 6),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _tipTile({
    required IconData icon,
    required Color color,
    required String title,
    required String detail,
  }) {
    return _card(
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          leading: CircleAvatar(
            backgroundColor: color.withValues(alpha: 0.12),
            foregroundColor: color,
            child: Icon(icon),
          ),
          title: Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w700, color: _ink),
          ),
          childrenPadding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              detail,
              style: const TextStyle(height: 1.5, color: Color(0xFF536257)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTips() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionHeading(
            'Section 4 of 4',
            'Keep it healthy.',
            'Small adjustments help your compost break down well and smell earthy.',
          ),
          _tipTile(
            icon: Icons.tune,
            color: const Color(0xFF4F7C55),
            title: 'Everyday care',
            detail:
                'Keep a mix of greens and browns, cover fresh food scraps with '
                'dry browns, and keep the pile damp like a wrung-out sponge. '
                'Turn it about once a week for airflow.',
          ),
          _tipTile(
            icon: Icons.check_circle_outline,
            color: const Color(0xFF6E8B42),
            title: 'How to tell it is ready',
            detail:
                'Finished compost is dark, crumbly, cool, and smells earthy. '
                'You should not be able to recognize most of the original '
                'ingredients. Depending on conditions, it can take a few months.',
          ),
          _tipTile(
            icon: Icons.build_outlined,
            color: const Color(0xFF9A6B3F),
            title: 'Common problems and quick fixes',
            detail:
                'Bad smell or a soggy pile: mix in dry leaves or shredded '
                'cardboard and turn it. A dry pile that is not breaking down: '
                'add a little water and some fresh greens. Pests: bury food '
                'scraps and avoid meat, dairy, and oily food.',
          ),
          const SizedBox(height: 8),
          const Text(
            'Quick check',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: _ink,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Is each item a green or a brown?',
            style: TextStyle(color: Color(0xFF5C6B60)),
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < _quiz.length; i++)
            _card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _quiz[i].$1,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: _ink,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final isGreen in [true, false])
                          ChoiceChip(
                            label: Text(isGreen ? 'Green' : 'Brown'),
                            selected: _answers[i] == isGreen,
                            selectedColor: _sage,
                            onSelected: (_) =>
                                setState(() => _answers[i] = isGreen),
                          ),
                      ],
                    ),
                    if (_answers.containsKey(i)) ...[
                      const SizedBox(height: 6),
                      Text(
                        _answers[i] == _quiz[i].$2
                            ? 'That’s right!'
                            : 'Not quite — try again.',
                        style: TextStyle(
                          color: _answers[i] == _quiz[i].$2
                              ? _forest
                              : const Color(0xFFAA563D),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _buildIntroduction(),
      _buildMaterials(),
      for (var i = 0; i < _steps.length; i++) _buildStepPage(i),
      _buildTips(),
    ];

    return Scaffold(
      backgroundColor: const Color(0xFFFCFDFB),
      appBar: AppBar(
        title: const Text('Home composting'),
        backgroundColor: const Color(0xFFFCFDFB),
        surfaceTintColor: Colors.transparent,
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 10, 22, 4),
              child: Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: _section / 4,
                        minHeight: 5,
                        backgroundColor: const Color(0xFFE6ECE4),
                        color: _forest,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'Section ' + _section.toString() + ' of 4',
                    style: const TextStyle(
                      fontSize: 12,
                      color: _forest,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView(
                controller: _controller,
                onPageChanged: (page) => setState(() => _page = page),
                children: pages,
              ),
            ),
            if (_page != 0)
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _goTo(_page - 1),
                          icon: const Icon(Icons.arrow_back),
                          label: const Text('Previous'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _forest,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            side: const BorderSide(color: Color(0xFFB8CDBA)),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _page == pages.length - 1
                              ? () => Navigator.pop(context)
                              : () => _goTo(_page + 1),
                          icon: Icon(
                            _page == pages.length - 1
                                ? Icons.check
                                : Icons.arrow_forward,
                          ),
                          label: Text(
                            _page == pages.length - 1
                                ? 'Finish'
                                : (_page >= 2 && _page < 5
                                      ? 'Next step'
                                      : 'Next'),
                          ),
                          style: FilledButton.styleFrom(
                            backgroundColor: _forest,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
