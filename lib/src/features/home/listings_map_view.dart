import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/theme/app_colors.dart';
import '../../data/repositories/public_listings_repository.dart';

/// Optional native view of the same approximate public pins as the offline map.
/// Never requests the device location or substitutes an address for a missing pin.
class ListingsMapView extends StatefulWidget {
  const ListingsMapView({
    super.key,
    required this.listings,
    required this.onOpen,
    this.radius,
    this.onSearch,
  });

  final List<PublicListing> listings;
  final ValueChanged<List<PublicListing>> onOpen;
  final ListingRadius? radius;
  final ValueChanged<ListingRadius>? onSearch;

  @override
  State<ListingsMapView> createState() => _ListingsMapViewState();
}

class _ListingsMapViewState extends State<ListingsMapView> {
  Set<Marker> _markers = {};
  int _generation = 0;
  ListingRadius? _viewport;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _buildMarkers();
  }

  @override
  void didUpdateWidget(covariant ListingsMapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.listings != widget.listings) _buildMarkers();
  }

  Future<void> _buildMarkers() async {
    final generation = ++_generation;
    final grouped = <ListingMapPoint, List<PublicListing>>{};
    for (final listing in widget.listings) {
      if (listing.hasPublicPin) {
        (grouped[listing.mapPin!] ??= []).add(listing);
      }
    }
    final markers = <Marker>{};
    final icons = <String, BitmapDescriptor>{};
    for (final entry in grouped.entries) {
      final point = entry.key;
      final matches = entry.value;
      final listing = matches.first;
      final amount = listing.monthlyRentJod ?? listing.salePriceJod;
      final label = matches.length > 1
          ? '${matches.length}'
          : amount == null
          ? context.t('mapShowMap')
          : context.t(
              listing.monthlyRentJod == null
                  ? 'mapSaleAmount'
                  : 'mapRentAmount',
              {'amount': amount},
            );
      final icon = icons[label] ??= await _priceBoxIcon(label);
      if (!mounted || generation != _generation) return;
      markers.add(
        Marker(
          markerId: MarkerId(listing.id),
          position: LatLng(point.latitude, point.longitude),
          icon: icon,
          consumeTapEvents: true,
          anchor: const Offset(0.5, 1),
          onTap: () => widget.onOpen(matches),
        ),
      );
    }
    if (mounted && generation == _generation) {
      setState(() => _markers = markers);
    }
  }

  /// Draws a rounded green pill with the price text and rasterizes it to a
  /// [BitmapDescriptor], giving an Airbnb-style price marker instead of the
  /// default map pin.
  Future<BitmapDescriptor> _priceBoxIcon(String text) async {
    final textPainter = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 28,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: Directionality.of(context),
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
    textPainter.dispose();

    final picture = recorder.endRecording();
    final image = await picture.toImage(width.ceil(), height.ceil());
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    picture.dispose();
    image.dispose();
    return BitmapDescriptor.bytes(bytes!.buffer.asUint8List());
  }

  @override
  Widget build(BuildContext context) {
    final center =
        widget.radius?.center ??
        widget.listings.firstOrNull?.mapPin ??
        const ListingMapPoint(3195, 3591);
    return LayoutBuilder(
      builder: (context, constraints) => Stack(
        children: [
          GoogleMap(
            initialCameraPosition: CameraPosition(
              target: LatLng(center.latitude, center.longitude),
              zoom: widget.radius == null ? 9 : 10,
            ),
            markers: _markers,
            myLocationButtonEnabled: false,
            mapToolbarEnabled: false,
            zoomControlsEnabled: true,
            onCameraMove: (position) {
              final target = position.target;
              final point = ListingMapPoint(
                (target.latitude * 50).round() * 2,
                (target.longitude * 50).round() * 2,
              );
              // Approximate the shorter half-span at the camera latitude.
              final km =
                  (156.543 *
                          math.cos(target.latitude * math.pi / 180) *
                          constraints.biggest.shortestSide /
                          (2 * math.pow(2, position.zoom)))
                      .round()
                      .clamp(1, 100);
              _viewport = point.isInArea ? ListingRadius(point, km) : null;
            },
            onCameraIdle: () {
              if (mounted) setState(() {});
            },
          ),
          if (widget.onSearch != null && _viewport != null)
            PositionedDirectional(
              top: 8,
              start: 8,
              end: 60,
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: FilledButton.tonal(
                  onPressed: () {
                    final area = _viewport;
                    if (area != null) widget.onSearch!(area);
                  },
                  child: Text(context.t('mapSearchThisArea')),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
