import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:google_maps_flutter_android/google_maps_flutter_android.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:go_router/go_router.dart';

import '../../core/geo/listing_geo.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/providers/listing_filter.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/listing.dart';

/// Loads the Android map engine ahead of time, so the first tap on Map doesn't
/// wait for it.
Future<void> warmUpMap() async {
  final maps = GoogleMapsFlutterPlatform.instance;
  if (maps is! GoogleMapsFlutterAndroid) return;
  try {
    await maps.warmup();
  } catch (_) {
    // Only a head start: the map still loads by itself when it is opened.
  }
}

/// The Map tab: listings as green "price box" markers (Airbnb-style), framed
/// so every home is in view. Prices never wait for the phone's location.
class ListingsMapView extends StatefulWidget {
  const ListingsMapView({
    super.key,
    required this.listings,
    required this.onAreaChanged,
    this.area,
    this.visible = true,
  });

  final List<Listing> listings;

  /// False while the map is kept ready behind the list, so that it stops
  /// following the phone's location.
  final bool visible;

  /// The part of the map being searched, if one was chosen.
  final MapArea? area;

  /// Called with the part of the map on screen, or null to search everywhere.
  final ValueChanged<MapArea?> onAreaChanged;

  @override
  State<ListingsMapView> createState() => _ListingsMapViewState();
}

class _ListingsMapViewState extends State<ListingsMapView> {
  static final Map<(String, double, bool), Future<BitmapDescriptor>> _icons = {};

  /// From this zoom on, neighbouring public pins no longer overlap.
  static const _separateZoom = 12.9;

  static const _bottomInset = AppDimens.navHeight + AppDimens.navBottomOffset;

  GoogleMapController? _controller;
  bool _locationAllowed = false;
  Set<Marker> _markers = {};
  bool _started = false;
  double _zoom = 0;
  double _groupedZoom = 0;

  /// Tells a move made by hand from the map framing the homes by itself.
  bool _touched = false;
  bool _movedByHand = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) {
      _buildMarkers(); // the language of the group labels may have changed
      return;
    }
    _started = true;
    _zoom = _frame().zoom;
    _buildMarkers();
    _askForLocation();
  }

  @override
  void didUpdateWidget(covariant ListingsMapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (listEquals(oldWidget.listings, widget.listings)) return;
    _buildMarkers();
    // The person chose this part of the map, so it stays where it is.
    if (widget.area != null) return;
    _touched = _movedByHand = false;
    _controller?.animateCamera(CameraUpdate.newCameraPosition(_frame()));
  }

  /// Only for the blue dot and the "my location" button.
  Future<void> _askForLocation() async {
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
      final allowed = permission == LocationPermission.always || permission == LocationPermission.whileInUse;
      if (mounted && allowed) setState(() => _locationAllowed = true);
    } catch (_) {
      // The map is fully usable without the phone's location.
    }
  }

  /// The camera that fits every home, worked out up front so the map loads one
  /// set of tiles instead of loading Amman and then moving.
  CameraPosition _frame() {
    if (widget.listings.isEmpty) {
      return CameraPosition(target: LatLng(ammanFallback.$1, ammanFallback.$2), zoom: 12);
    }
    final points = widget.listings.map(listingCoordinates);
    final south = points.map((p) => p.$1).reduce(math.min);
    final north = points.map((p) => p.$1).reduce(math.max);
    final west = points.map((p) => p.$2).reduce(math.min);
    final east = points.map((p) => p.$2).reduce(math.max);
    final latitude = (south + north) / 2;

    // At zoom z the world is 256 * 2^z points wide.
    final screen = MediaQuery.sizeOf(context);
    double zoomFor(double points, double degrees) =>
        degrees <= 0 ? 14 : math.log(points * 360 / (256 * degrees)) / math.ln2;
    final zoom = math.min(
      zoomFor(screen.width * 0.75, east - west),
      zoomFor(screen.height * 0.4, (north - south) / math.cos(latitude * math.pi / 180)),
    );
    return CameraPosition(target: LatLng(latitude, (west + east) / 2), zoom: zoom.clamp(6, 14).toDouble());
  }

  /// Homes whose prices would cover each other at the current zoom.
  List<List<Listing>> _groups() {
    if (_zoom >= _separateZoom) {
      return [
        for (final listing in widget.listings) [listing],
      ];
    }
    final scale = 256 * math.pow(2, _zoom) / 360; // points per degree
    final groups = <List<Listing>>[];
    for (final listing in widget.listings) {
      final (lat, lng) = listingCoordinates(listing);
      final near = groups.where((group) {
        final (groupLat, groupLng) = listingCoordinates(group.first);
        return (groupLng - lng).abs() * scale < 76 &&
            (groupLat - lat).abs() * scale / math.cos(lat * math.pi / 180) < 34;
      }).firstOrNull;
      near == null ? groups.add([listing]) : near.add(listing);
    }
    return groups;
  }

  Future<void> _buildMarkers() async {
    final listings = widget.listings;
    final zoom = _groupedZoom = _zoom;
    final pixelRatio = MediaQuery.devicePixelRatioOf(context);
    final groups = _groups();
    final icons = await Future.wait([
      for (final group in groups)
        _icon(
          group.length == 1 ? '${group.single.priceText} JOD' : context.count('homes', group.length),
          pixelRatio,
          isGroup: group.length > 1,
        ),
    ]);
    if (!mounted || listings != widget.listings || zoom != _groupedZoom) return;

    // Public pins are rounded, so homes can share one: stack those prices.
    final sharing = <(double, double), int>{};
    final markers = <Marker>{};
    for (final (i, group) in groups.indexed) {
      final listing = group.first;
      final point = listingCoordinates(listing);
      final position = LatLng(point.$1, point.$2);
      final above = sharing.update(point, (n) => n + 1, ifAbsent: () => 0);
      markers.add(
        Marker(
          markerId: MarkerId(group.length == 1 ? listing.id : 'group-${listing.id}'),
          position: position,
          icon: icons[i],
          anchor: Offset(0.5, 1.0 + above),
          onTap: () => group.length == 1
              ? context.push('/details/${listing.id}')
              : _controller?.animateCamera(
                  CameraUpdate.newLatLngZoom(position, math.min(_zoom + 2, _separateZoom + 0.1)),
                ),
        ),
      );
    }
    setState(() => _markers = markers);
  }

  void _cameraStopped() {
    if (_touched && !_movedByHand) setState(() => _movedByHand = true);
    _regroup();
  }

  Future<void> _searchHere() async {
    final bounds = await _controller?.getVisibleRegion();
    if (bounds == null || !mounted) return;
    setState(() => _touched = _movedByHand = false);
    widget.onAreaChanged((
      south: bounds.southwest.latitude,
      west: bounds.southwest.longitude,
      north: bounds.northeast.latitude,
      east: bounds.northeast.longitude,
    ));
  }

  void _regroup() {
    final wasSeparate = _groupedZoom >= _separateZoom;
    final isSeparate = _zoom >= _separateZoom;
    if (wasSeparate && isSeparate) return;
    if ((_zoom - _groupedZoom).abs() >= 0.25) _buildMarkers();
  }

  static Future<BitmapDescriptor> _icon(String text, double pixelRatio, {required bool isGroup}) => _icons.putIfAbsent(
    (text, pixelRatio, isGroup),
    () => _pill(
      text,
      pixelRatio,
      fill: isGroup ? Colors.white : AppColors.green,
      ink: isGroup ? AppColors.green : Colors.white,
    ),
  );

  /// Draws a rounded pill (green for a price, white for a group) and rasterizes it to a
  /// [BitmapDescriptor], giving an Airbnb-style price marker instead of the
  /// default map pin.
  static Future<BitmapDescriptor> _pill(
    String text,
    double pixelRatio, {
    required Color fill,
    required Color ink,
  }) async {
    final textPainter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(color: ink, fontSize: 13, fontWeight: FontWeight.w700),
      ),
      textDirection: RegExp(r'[\u0600-\u06FF]').hasMatch(text) ? TextDirection.rtl : TextDirection.ltr,
    )..layout();

    const paddingH = 10.0;
    const paddingV = 7.0;
    const margin = 2.0; // room for the outline and shadow
    final pill = Rect.fromLTWH(margin, margin, textPainter.width + paddingH * 2, textPainter.height + paddingV * 2);
    final size = Size(pill.width + margin * 2, pill.height + margin * 2);

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(pixelRatio);
    final shape = RRect.fromRectAndRadius(pill, Radius.circular(pill.height / 2));
    canvas
      ..drawRRect(shape.shift(const Offset(0, 1)), Paint()..color = Colors.black.withValues(alpha: 0.25))
      ..drawRRect(shape, Paint()..color = fill)
      ..drawRRect(
        shape,
        Paint()
          ..color = ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
    textPainter.paint(canvas, pill.topLeft + const Offset(paddingH, paddingV));

    final picture = recorder.endRecording();
    final image = await picture.toImage((size.width * pixelRatio).ceil(), (size.height * pixelRatio).ceil());
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    picture.dispose();
    image.dispose();
    textPainter.dispose();
    return BitmapDescriptor.bytes(bytes!.buffer.asUint8List(), imagePixelRatio: pixelRatio);
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Listener(
        onPointerDown: (_) => _touched = true,
        child: GoogleMap(
          initialCameraPosition: _frame(),
          markers: _markers,
          // Keeps the Google logo and the camera's centre clear of the nav bar.
          padding: EdgeInsets.only(bottom: _bottomInset + MediaQuery.paddingOf(context).bottom),
          myLocationEnabled: _locationAllowed && widget.visible,
          myLocationButtonEnabled: _locationAllowed,
          zoomControlsEnabled: false,
          mapToolbarEnabled: false,
          // The map, not the page behind it, follows the finger.
          gestureRecognizers: {Factory<OneSequenceGestureRecognizer>(EagerGestureRecognizer.new)},
          onCameraMove: (camera) => _zoom = camera.zoom,
          onCameraIdle: _cameraStopped,
          onMapCreated: (controller) => _controller = controller,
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
