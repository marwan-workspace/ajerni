import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/theme/app_colors.dart';
import '../../data/repositories/public_listings_repository.dart';

const _darkMapStyle = '''
[
  {"elementType":"geometry","stylers":[{"color":"#1c211f"}]},
  {"elementType":"labels.text.fill","stylers":[{"color":"#9aa59f"}]},
  {"elementType":"labels.text.stroke","stylers":[{"color":"#1c211f"}]},
  {"featureType":"road","elementType":"geometry","stylers":[{"color":"#2c3531"}]},
  {"featureType":"water","elementType":"geometry","stylers":[{"color":"#14242b"}]},
  {"featureType":"poi","stylers":[{"visibility":"off"}]}
]
''';

/// Zoom-aware spatial clustering for approximate public listing pins.
/// Keeps overlapping pins grouped cleanly and separates nearby pins when zoomed.
List<({ListingMapPoint anchor, List<PublicListing> matches})>
clusterPublicListings(
  List<PublicListing> listings, {
  required double zoom,
}) {
  final pinned = listings.where((l) => l.hasPublicPin).toList(growable: false);
  if (pinned.isEmpty) return const [];
  // At country/city zoom, cluster pins within a degree threshold; at closer zoom
  // only group overlapping/identical approximate grid cells.
  final thresholdDeg = zoom >= 13.0
      ? 0.005
      : zoom >= 11.0
      ? 0.025
      : zoom >= 9.5
      ? 0.06
      : 0.14;

  final clusters = <({ListingMapPoint anchor, List<PublicListing> matches})>[];
  for (final listing in pinned) {
    final pin = listing.mapPin!;
    ({ListingMapPoint anchor, List<PublicListing> matches})? target;
    for (final cluster in clusters) {
      if ((cluster.anchor.latitude - pin.latitude).abs() <= thresholdDeg &&
          (cluster.anchor.longitude - pin.longitude).abs() <= thresholdDeg) {
        target = cluster;
        break;
      }
    }
    if (target != null) {
      target.matches.add(listing);
    } else {
      clusters.add((anchor: pin, matches: [listing]));
    }
  }
  return clusters;
}

/// Optional native view of the same approximate public pins as the offline map.
/// Never requests the device location or substitutes an address for a missing pin.
class ListingsMapView extends StatefulWidget {
  const ListingsMapView({
    super.key,
    required this.listings,
    required this.onOpen,
    this.radius,
    this.selectedListingId,
    this.onSearch,
    this.loading = false,
  });

  final List<PublicListing> listings;
  final ValueChanged<List<PublicListing>> onOpen;
  final ListingRadius? radius;
  final String? selectedListingId;
  final ValueChanged<ListingRadius>? onSearch;
  final bool loading;

  @override
  State<ListingsMapView> createState() => _ListingsMapViewState();
}

class _ListingsMapViewState extends State<ListingsMapView> {
  GoogleMapController? _controller;
  Set<Marker> _markers = {};
  int _generation = 0;
  double _zoom = 10;
  ListingRadius? _viewport;
  bool _moved = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _buildMarkers();
  }

  @override
  void didUpdateWidget(covariant ListingsMapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.listings != widget.listings ||
        oldWidget.selectedListingId != widget.selectedListingId) {
      _buildMarkers();
    }
    if (oldWidget.selectedListingId != widget.selectedListingId &&
        widget.selectedListingId != null) {
      final selected = widget.listings
          .where((l) => l.id == widget.selectedListingId && l.hasPublicPin)
          .firstOrNull;
      if (selected != null) {
        _animateTo(selected.mapPin!, zoom: math.max(_zoom, 12));
      }
    } else if (oldWidget.radius != widget.radius && widget.radius != null) {
      _animateTo(widget.radius!.center, zoom: _zoomForKm(widget.radius!.km));
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  double _zoomForKm(int km) {
    if (km <= 5) return 12.2;
    if (km <= 10) return 11.2;
    if (km <= 25) return 10.0;
    if (km <= 50) return 9.0;
    return 8.0;
  }

  void _animateTo(ListingMapPoint point, {double? zoom}) {
    final ctrl = _controller;
    if (ctrl == null) return;
    unawaited(
      ctrl.animateCamera(
        zoom == null
            ? CameraUpdate.newLatLng(LatLng(point.latitude, point.longitude))
            : CameraUpdate.newLatLngZoom(
                LatLng(point.latitude, point.longitude),
                zoom,
              ),
      ),
    );
  }

  Future<void> _buildMarkers() async {
    final generation = ++_generation;
    final clusters = clusterPublicListings(widget.listings, zoom: _zoom);
    final markers = <Marker>{};
    final icons = <(String, bool), BitmapDescriptor>{};
    for (final cluster in clusters) {
      final point = cluster.anchor;
      final matches = cluster.matches;
      final listing = matches.first;
      final active =
          widget.selectedListingId != null &&
          matches.any((m) => m.id == widget.selectedListingId);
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
      final icon = icons[(label, active)] ??= await _priceBoxIcon(
        label,
        highlighted: active,
      );
      if (!mounted || generation != _generation) return;
      final hasDistinctCoords =
          matches.map((m) => m.mapPin).toSet().length > 1;
      markers.add(
        Marker(
          markerId: MarkerId(
            matches.length > 1
                ? 'cluster_${point.latitudeE2}_${point.longitudeE2}_${matches.length}'
                : listing.id,
          ),
          position: LatLng(point.latitude, point.longitude),
          icon: icon,
          zIndexInt: active ? 2 : 1,
          consumeTapEvents: true,
          anchor: const Offset(0.5, 1),
          onTap: () {
            if (matches.length > 1 && hasDistinctCoords && _zoom < 13.0) {
              _animateTo(point, zoom: math.min(_zoom + 2.0, 14.0));
            } else {
              widget.onOpen(matches);
            }
          },
        ),
      );
    }
    if (mounted && generation == _generation) {
      setState(() => _markers = markers);
    }
  }

  Future<BitmapDescriptor> _priceBoxIcon(
    String text, {
    required bool highlighted,
  }) async {
    final textPainter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: highlighted ? AppColors.green : Colors.white,
          fontSize: highlighted ? 30 : 27,
          fontWeight: FontWeight.w800,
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

    final shadowPaint = Paint()..color = Colors.black.withValues(alpha: 0.28);
    canvas.drawRRect(rrect.shift(const Offset(0, 3)), shadowPaint);

    final fillPaint = Paint()
      ..color = highlighted ? Colors.white : AppColors.green;
    canvas.drawRRect(rrect, fillPaint);
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = highlighted ? AppColors.green : Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = highlighted ? 3.5 : 2,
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
    final dark = Theme.of(context).brightness == Brightness.dark;
    final center =
        widget.radius?.center ??
        widget.listings.where((l) => l.hasPublicPin).firstOrNull?.mapPin ??
        const ListingMapPoint(3195, 3591);
    final circles = widget.radius == null
        ? const <Circle>{}
        : {
            Circle(
              circleId: const CircleId('ajerni-search-radius'),
              center: LatLng(
                widget.radius!.center.latitude,
                widget.radius!.center.longitude,
              ),
              radius: widget.radius!.km * 1000.0,
              fillColor: AppColors.green.withValues(alpha: 0.14),
              strokeColor: AppColors.green,
              strokeWidth: 2,
            ),
          };
    return LayoutBuilder(
      builder: (context, constraints) => Stack(
        children: [
          GoogleMap(
            style: dark ? _darkMapStyle : null,
            initialCameraPosition: CameraPosition(
              target: LatLng(center.latitude, center.longitude),
              zoom: widget.radius == null
                  ? 10
                  : _zoomForKm(widget.radius!.km),
            ),
            markers: _markers,
            circles: circles,
            myLocationButtonEnabled: false,
            mapToolbarEnabled: false,
            zoomControlsEnabled: true,
            onMapCreated: (controller) => _controller = controller,
            onCameraMove: (position) {
              _zoom = position.zoom;
              _moved = true;
              final target = position.target;
              final point = ListingMapPoint(
                (target.latitude * 50).round() * 2,
                (target.longitude * 50).round() * 2,
              );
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
              if (!mounted) return;
              _buildMarkers();
              setState(() {});
            },
          ),
          if (widget.loading)
            const Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: LinearProgressIndicator(),
            ),
          if (widget.onSearch != null && _moved && _viewport != null)
            PositionedDirectional(
              top: 8,
              start: 8,
              end: 60,
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: FilledButton.tonalIcon(
                  onPressed: () {
                    final area = _viewport;
                    if (area != null) {
                      setState(() => _moved = false);
                      widget.onSearch!(area);
                    }
                  },
                  icon: const Icon(Icons.travel_explore, size: 16),
                  label: Text(context.t('mapSearchThisArea')),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
