import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../core/geo/listing_geo.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/providers/listing_filter.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/journey_widgets.dart';
import '../../data/models/listing.dart';

/// The Map tab: listings as green "price box" markers (Airbnb-style), framed
/// so every home is in view. OpenStreetMap needs no key.
class ListingsMapView extends StatefulWidget {
  const ListingsMapView({super.key, required this.listings, required this.onAreaChanged, this.area});

  /// Homes with a known place; see [listingCoordinates].
  final List<Listing> listings;

  /// The part of the map being searched, if one was chosen.
  final MapArea? area;

  /// Called with the part of the map on screen, or null to search everywhere.
  final ValueChanged<MapArea?> onAreaChanged;

  @override
  State<ListingsMapView> createState() => _ListingsMapViewState();
}

class _ListingsMapViewState extends State<ListingsMapView> {
  /// From this zoom on, neighbouring public pins no longer overlap.
  static const _separateZoom = 12.9;
  static const _markerSize = Size(108, 34);

  final _map = MapController();
  double _groupedZoom = 12;

  /// Tells a move made by hand from the map framing the homes by itself.
  bool _movedByHand = false;
  LatLng? _me;

  @override
  void didUpdateWidget(covariant ListingsMapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The person chose this part of the map, so it stays where it is.
    if (widget.area != null || listEquals(oldWidget.listings, widget.listings)) return;
    _movedByHand = false;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.listings.isNotEmpty) _map.fitCamera(_frame());
    });
  }

  @override
  void dispose() {
    _map.dispose();
    super.dispose();
  }

  double get _bottomInset => AppDimens.navHeight + AppDimens.navBottomOffset + MediaQuery.paddingOf(context).bottom;

  static LatLng _point(Listing listing) {
    final (lat, lng) = listingCoordinates(listing)!;
    return LatLng(lat, lng);
  }

  /// Fits every home, clear of the nav bar.
  CameraFit _frame() => CameraFit.coordinates(
    coordinates: [for (final listing in widget.listings) _point(listing)],
    padding: EdgeInsets.fromLTRB(56, 64, 56, _bottomInset + 24),
    minZoom: 6,
    maxZoom: 14,
  );

  /// Homes whose prices would cover each other at the current zoom. Public pins
  /// are rounded, so close up a group is the homes that share one pin.
  Iterable<List<Listing>> _groups() {
    if (_groupedZoom >= _separateZoom) {
      final pins = <LatLng, List<Listing>>{};
      for (final listing in widget.listings) {
        pins.putIfAbsent(_point(listing), () => []).add(listing);
      }
      return pins.values;
    }
    final scale = 256 * math.pow(2, _groupedZoom) / 360; // points per degree
    final groups = <List<Listing>>[];
    for (final listing in widget.listings) {
      final (lat, lng) = listingCoordinates(listing)!;
      final near = groups.where((group) {
        final (groupLat, groupLng) = listingCoordinates(group.first)!;
        return (groupLng - lng).abs() * scale < 76 &&
            (groupLat - lat).abs() * scale / math.cos(lat * math.pi / 180) < 34;
      }).firstOrNull;
      near == null ? groups.add([listing]) : near.add(listing);
    }
    return groups;
  }

  bool get _isAr => Localizations.localeOf(context).languageCode == 'ar';

  String _price(Listing home) => '${home.priceJod} ${_isAr ? 'دينار' : 'JOD'}';

  Marker _marker(List<Listing> group) {
    final isGroup = group.length > 1;
    return Marker(
      point: _point(group.first),
      width: _markerSize.width,
      height: _markerSize.height,
      alignment: Alignment.topCenter,
      child: _Pill(
        text: isGroup ? context.count('homes', group.length) : _price(group.first),
        isGroup: isGroup,
        onTap: () {
          if (!isGroup) {
            context.push('/details/${group.first.id}');
          } else if (_groupedZoom >= _separateZoom) {
            _showHomes(group);
          } else {
            _map.move(_point(group.first), math.min(_map.camera.zoom + 2, _separateZoom + 0.1));
          }
        },
      ),
    );
  }

  void _showHomes(List<Listing> homes) {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      backgroundColor: AppColors.card,
      builder: (sheet) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final home in homes)
              ListTile(
                title: Text(home.title(_isAr), style: context.type.body),
                subtitle: Text(_isAr ? home.areaAr : home.areaEn),
                trailing: Text(_price(home), style: context.type.body.copyWith(fontWeight: FontWeight.w700)),
                onTap: () {
                  Navigator.pop(sheet);
                  context.push('/details/${home.id}');
                },
              ),
          ],
        ),
      ),
    );
  }

  void _cameraMoved(MapCamera camera, bool byHand) {
    final wasSeparate = _groupedZoom >= _separateZoom;
    final isSeparate = camera.zoom >= _separateZoom;
    final regroup = wasSeparate != isSeparate || (!isSeparate && (camera.zoom - _groupedZoom).abs() >= 0.25);
    if (!regroup && (!byHand || _movedByHand)) return;
    setState(() {
      if (regroup) _groupedZoom = camera.zoom;
      if (byHand) _movedByHand = true;
    });
  }

  void _searchHere() {
    final bounds = _map.camera.visibleBounds;
    setState(() => _movedByHand = false);
    widget.onAreaChanged((south: bounds.south, west: bounds.west, north: bounds.north, east: bounds.east));
  }

  /// Location is only asked for when the person taps the button.
  Future<void> _goToMe() async {
    final here = await currentOrFallbackLocation();
    if (!mounted) return;
    final point = LatLng(here.$1, here.$2);
    setState(() => _me = here == ammanFallback ? null : point);
    _map.move(point, 13);
    if (_me == null) showNotice(context, 'locationUnavailable');
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      FlutterMap(
        mapController: _map,
        options: MapOptions(
          initialCenter: LatLng(ammanFallback.$1, ammanFallback.$2),
          initialZoom: 12,
          initialCameraFit: widget.listings.isEmpty ? null : _frame(),
          minZoom: 6,
          maxZoom: 18,
          backgroundColor: AppColors.sand,
          interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
          onMapReady: () => setState(() => _groupedZoom = _map.camera.zoom),
          onPositionChanged: _cameraMoved,
        ),
        children: [
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.ajerni.ajerni_app',
            maxNativeZoom: 19,
          ),
          if (_me != null)
            CircleLayer(
              circles: [
                CircleMarker(
                  point: _me!,
                  radius: 8,
                  color: Colors.blue,
                  borderColor: Colors.white,
                  borderStrokeWidth: 3,
                ),
              ],
            ),
          MarkerLayer(markers: [for (final group in _groups()) _marker(group)]),
        ],
      ),
      PositionedDirectional(
        bottom: _bottomInset + 6,
        end: 8,
        child: const ColoredBox(
          color: Color(0xCCFFFFFF),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child: Text(
              '© OpenStreetMap contributors',
              textDirection: TextDirection.ltr,
              style: TextStyle(fontSize: 10, color: Colors.black87),
            ),
          ),
        ),
      ),
      PositionedDirectional(
        top: 8,
        start: 8,
        child: IconButton.filled(
          tooltip: context.t('myLocation'),
          style: IconButton.styleFrom(backgroundColor: AppColors.card, foregroundColor: AppColors.green, elevation: 3),
          onPressed: _goToMe,
          icon: const Icon(Icons.my_location),
        ),
      ),
      if (_movedByHand || widget.area != null)
        PositionedDirectional(
          top: 12,
          start: 60, // clear of the "my location" button
          end: 60,
          child: Center(
            child: _movedByHand
                ? _AreaButton(icon: Icons.search, label: context.t('mapSearchArea'), onTap: _searchHere)
                : _AreaButton(
                    icon: Icons.close,
                    label: context.t('mapClearArea'),
                    onTap: () => widget.onAreaChanged(null),
                  ),
          ),
        ),
    ],
  );
}

/// Green for one price, white for a group of homes.
class _Pill extends StatelessWidget {
  const _Pill({required this.text, required this.isGroup, required this.onTap});

  final String text;
  final bool isGroup;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ink = isGroup ? AppColors.green : Colors.white;
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Center(
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: isGroup ? Colors.white : AppColors.green,
              shape: StadiumBorder(side: BorderSide(color: ink, width: 1.2)),
              shadows: const [BoxShadow(color: Color(0x40000000), offset: Offset(0, 1))],
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Text(
                text,
                maxLines: 1,
                textScaler: TextScaler.noScaling,
                style: context.type.body.copyWith(color: ink, fontSize: 13, height: 1.2, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AreaButton extends StatelessWidget {
  const _AreaButton({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.card,
    elevation: 3,
    shape: const StadiumBorder(),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: AppColors.green),
            const SizedBox(width: 8),
            Flexible(
              child: Text(label, style: context.type.body.copyWith(color: AppColors.green, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      ),
    ),
  );
}
