import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_localizations.dart';
import '../../data/repositories/public_listings_repository.dart';
import 'listing_prices.dart';

// Natural Earth 1:110m Jordan outline, via the world.geo.json distribution.
const _jordanOutline = <(double, double)>[
  (35.545665, 32.393992),
  (35.719918, 32.709192),
  (36.834062, 32.312938),
  (38.792341, 33.378686),
  (39.195468, 32.161009),
  (39.004886, 32.010217),
  (37.002166, 31.508413),
  (37.998849, 30.5085),
  (37.66812, 30.338665),
  (37.503582, 30.003776),
  (36.740528, 29.865283),
  (36.501214, 29.505254),
  (36.068941, 29.197495),
  (34.956037, 29.356555),
  (34.922603, 29.501326),
  (35.420918, 31.100066),
  (35.397561, 31.489086),
  (35.545252, 31.782505),
];

const _referenceCities = <(String, ListingMapPoint)>[
  ('mapCityIrbid', ListingMapPoint(3256, 3585)),
  ('mapCityAmman', ListingMapPoint(3195, 3591)),
  ('mapCityKarak', ListingMapPoint(3119, 3570)),
  ('mapCityMaan', ListingMapPoint(3019, 3573)),
  ('mapCityAqaba', ListingMapPoint(2953, 3501)),
];

class _MapProjection {
  _MapProjection(Size size)
    : center = size.center(Offset.zero),
      scale = math.min(size.width / 4.9, size.height / 4.75);

  final Offset center;
  final double scale;
  static const _longitudeScale = 0.854;

  Offset coordinate(double longitude, double latitude) =>
      center +
      Offset(
        (longitude - 37.2) * scale * _longitudeScale,
        (31.3 - latitude) * scale,
      );

  Offset point(ListingMapPoint point) =>
      coordinate(point.longitude, point.latitude);

  ListingMapPoint? areaAt(Offset offset) {
    final latitude = 31.3 - (offset.dy - center.dy) / scale;
    final longitude =
        37.2 + (offset.dx - center.dx) / (scale * _longitudeScale);
    final point = ListingMapPoint(
      (latitude * 50).round() * 2,
      (longitude * 50).round() * 2,
    );
    return point.isInArea ? point : null;
  }
}

class _RegionPainter extends CustomPainter {
  const _RegionPainter({this.radius});
  final ListingRadius? radius;

  @override
  void paint(Canvas canvas, Size size) {
    final projection = _MapProjection(size);
    final boundary = Path();
    for (var index = 0; index < _jordanOutline.length; index++) {
      final (longitude, latitude) = _jordanOutline[index];
      final point = projection.coordinate(longitude, latitude);
      if (index == 0) {
        boundary.moveTo(point.dx, point.dy);
      } else {
        boundary.lineTo(point.dx, point.dy);
      }
    }
    boundary.close();
    canvas.drawPath(boundary, Paint()..color = const Color(0xfff0ebd8));
    canvas.drawPath(
      boundary,
      Paint()
        ..color = const Color(0xff687e72)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
    final area = radius;
    if (area != null) {
      final center = projection.point(area.center);
      final distance = projection.scale * area.km / 111.195;
      canvas.drawCircle(
        center,
        distance,
        Paint()..color = const Color(0x30307867),
      );
      canvas.drawCircle(
        center,
        distance,
        Paint()
          ..color = const Color(0xff2b7363)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
    }
  }

  @override
  bool shouldRepaint(_RegionPainter oldDelegate) =>
      oldDelegate.radius != radius;
}

class ListingAreaMap extends StatelessWidget {
  const ListingAreaMap({
    super.key,
    this.listings = const [],
    this.selected,
    this.radius,
    this.onSelectArea,
  });
  final List<PublicListing> listings;
  final ListingMapPoint? selected;
  final ListingRadius? radius;
  final ValueChanged<ListingMapPoint>? onSelectArea;

  void _openListings(BuildContext context, List<PublicListing> matches) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final listing in matches)
              ListTile(
                title: Text(listing.title),
                subtitle: ListingPrices(listing: listing),
                onTap: () {
                  Navigator.pop(sheet);
                  context.push('/browse/${Uri.encodeComponent(listing.id)}');
                },
              ),
          ],
        ),
      ),
    );
  }

  static const _pinSize = 36.0;

  // Work in map coordinates, anchored to a public pin. Close points share
  // the existing chooser until there is room to tap them separately.
  Iterable<Widget> _markers(
    BuildContext context,
    _MapProjection projection,
    double inverseZoom,
  ) sync* {
    final groups = <Offset, List<PublicListing>>{};
    final span = _pinSize * inverseZoom;
    for (final listing in listings) {
      final pin = listing.mapPin;
      if (pin == null) continue;
      final point = projection.point(pin);
      final anchor = groups.keys.firstWhere(
        (other) =>
            (other.dx - point.dx).abs() < span &&
            (other.dy - point.dy).abs() < span,
        orElse: () => point,
      );
      (groups[anchor] ??= []).add(listing);
    }
    for (final entry in groups.entries) {
      final matches = entry.value;
      final count = matches.length;
      yield Positioned(
        left: entry.key.dx - _pinSize / 2,
        top: entry.key.dy - _pinSize / 2,
        child: Transform.scale(
          scale: inverseZoom,
          child: SizedBox.square(
            dimension: _pinSize,
            child: IconButton.filled(
              padding: EdgeInsets.zero,
              tooltip: count == 1
                  ? matches.single.title
                  : context.t('mapListingCount', {'count': count}),
              onPressed: () => _openListings(context, matches),
              icon: count == 1
                  ? const Icon(Icons.location_on_outlined, size: 20)
                  : Text('$count'),
            ),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: ColoredBox(
        color: const Color(0xffe2efec),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final size = constraints.biggest;
            final projection = _MapProjection(size);
            return Stack(
              children: [
                Positioned.fill(
                  child: InteractiveViewer.builder(
                    maxScale: 8,
                    builder: (context, viewport) {
                      final inverseZoom =
                          (viewport.point1.x - viewport.point0.x) / size.width;
                      return SizedBox.fromSize(
                        size: size,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTapUp: onSelectArea == null
                              ? null
                              : (details) {
                                  if (projection.areaAt(details.localPosition)
                                      case final ListingMapPoint point) {
                                    onSelectArea!(point);
                                  }
                                },
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              CustomPaint(
                                painter: _RegionPainter(radius: radius),
                              ),
                              for (final (label, point) in _referenceCities)
                                Positioned(
                                  left: projection.point(point).dx + 4,
                                  top: projection.point(point).dy - 6,
                                  child: IgnorePointer(
                                    child: Text(
                                      context.t(label),
                                      style: const TextStyle(
                                        fontSize: 10,
                                        color: Color(0xff3d5147),
                                      ),
                                    ),
                                  ),
                                ),
                              ..._markers(context, projection, inverseZoom),
                              if (selected case final ListingMapPoint point)
                                Positioned(
                                  left: projection.point(point).dx - 14,
                                  top: projection.point(point).dy - 14,
                                  child: const IgnorePointer(
                                    child: Icon(
                                      Icons.place,
                                      size: 28,
                                      color: Color(0xff1f5f52),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const Positioned(
                  left: 8,
                  bottom: 5,
                  child: IgnorePointer(
                    child: Text(
                      'Natural Earth',
                      style: TextStyle(fontSize: 10, color: Color(0xff42594f)),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

Future<ListingMapPoint?> pickListingArea(
  BuildContext context, {
  ListingMapPoint? initial,
  required bool publicPin,
}) => Navigator.of(context).push(
  MaterialPageRoute<ListingMapPoint>(
    builder: (_) => _PickListingArea(initial: initial, publicPin: publicPin),
  ),
);

class _PickListingArea extends StatefulWidget {
  const _PickListingArea({required this.initial, required this.publicPin});
  final ListingMapPoint? initial;
  final bool publicPin;

  @override
  State<_PickListingArea> createState() => _PickListingAreaState();
}

class _PickListingAreaState extends State<_PickListingArea> {
  late ListingMapPoint? _point = widget.initial;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.t('mapChooseArea'))),
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              context.t(
                widget.publicPin ? 'mapPublicPinHelp' : 'mapRadiusHelp',
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: ListingAreaMap(
                selected: _point,
                onSelectArea: (point) => setState(() => _point = point),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _point == null
                  ? null
                  : () => Navigator.pop(context, _point),
              child: Text(context.t('mapUseArea')),
            ),
          ],
        ),
      ),
    ),
  );
}
