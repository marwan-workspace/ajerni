import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:go_router/go_router.dart';

import '../../core/geo/listing_geo.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/listing.dart';

/// The Map tab: listings as green "price box" markers (Airbnb-style),
/// centered on the device's current location by default.
class ListingsMapView extends StatefulWidget {
  const ListingsMapView({super.key, required this.listings});

  final List<Listing> listings;

  @override
  State<ListingsMapView> createState() => _ListingsMapViewState();
}

class _ListingsMapViewState extends State<ListingsMapView> {
  GoogleMapController? _controller;
  (double, double)? _center;
  bool _locating = true;
  Set<Marker> _markers = {};
  final Map<int, BitmapDescriptor> _priceIcons = {};

  @override
  void initState() {
    super.initState();
    _locate();
  }

  @override
  void didUpdateWidget(covariant ListingsMapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.listings != widget.listings) _buildMarkers();
  }

  Future<void> _locate() async {
    final center = await currentOrFallbackLocation();
    if (!mounted) return;
    setState(() {
      _center = center;
      _locating = false;
    });
    await _buildMarkers();
    final (lat, lng) = center;
    _controller?.animateCamera(CameraUpdate.newLatLngZoom(LatLng(lat, lng), 13));
  }

  Future<void> _buildMarkers() async {
    final markers = <Marker>{};
    for (final listing in widget.listings) {
      final icon = await _iconFor(listing.priceJod);
      final (lat, lng) = listingCoordinates(listing);
      markers.add(
        Marker(
          markerId: MarkerId(listing.id),
          position: LatLng(lat, lng),
          icon: icon,
          anchor: const Offset(0.5, 1),
          onTap: () => context.push('/details/${listing.id}'),
        ),
      );
    }
    if (!mounted) return;
    setState(() => _markers = markers);
  }

  Future<BitmapDescriptor> _iconFor(int priceJod) async {
    final cached = _priceIcons[priceJod];
    if (cached != null) return cached;
    final icon = await _priceBoxIcon('$priceJod JOD');
    _priceIcons[priceJod] = icon;
    return icon;
  }

  /// Draws a rounded green pill with the price text and rasterizes it to a
  /// [BitmapDescriptor], giving an Airbnb-style price marker instead of the
  /// default map pin.
  Future<BitmapDescriptor> _priceBoxIcon(String text) async {
    final textPainter = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w700),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    const paddingH = 20.0;
    const paddingV = 14.0;
    final width = textPainter.width + paddingH * 2;
    final height = textPainter.height + paddingV * 2;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final rect = Rect.fromLTWH(0, 0, width, height);
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(height / 2));

    final shadowPaint = Paint()..color = Colors.black.withValues(alpha: 0.25);
    canvas.drawRRect(rrect.shift(const Offset(0, 2)), shadowPaint);

    final fillPaint = Paint()..color = AppColors.green;
    canvas.drawRRect(rrect, fillPaint);
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );

    textPainter.paint(canvas, Offset(paddingH, paddingV));

    final picture = recorder.endRecording();
    final image = await picture.toImage(width.ceil(), height.ceil());
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    return BitmapDescriptor.bytes(bytes!.buffer.asUint8List());
  }

  @override
  Widget build(BuildContext context) {
    final center = _center ?? ammanFallback;
    final (lat, lng) = center;

    return Stack(
      children: [
        GoogleMap(
          initialCameraPosition: CameraPosition(target: LatLng(lat, lng), zoom: 13),
          markers: _markers,
          myLocationEnabled: true,
          myLocationButtonEnabled: true,
          zoomControlsEnabled: false,
          onMapCreated: (controller) => _controller = controller,
        ),
        if (_locating)
          Positioned(
            top: 12,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.card,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: AppColors.border),
                ),
                child: Text(context.t('mapLocating'), style: context.type.small),
              ),
            ),
          ),
      ],
    );
  }
}
