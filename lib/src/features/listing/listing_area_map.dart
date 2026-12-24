import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common_widgets.dart' show DirectionalIcon, ltr;
import '../../core/widgets/glass_app_bar.dart';
import '../../data/repositories/public_listings_repository.dart';
import '../home/listings_map_view.dart';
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

// Public approximate Amman neighborhood centers for regional map orientation.
// Never represents exact streets or residential addresses.
const _ammanDistricts = <(String, ListingMapPoint)>[
  ('mapDistrictAbdoun', ListingMapPoint(3194, 3588)),
  ('mapDistrictKhalda', ListingMapPoint(3200, 3584)),
  ('mapDistrictShmeisani', ListingMapPoint(3196, 3590)),
  ('mapDistrictJubeiha', ListingMapPoint(3202, 3586)),
  ('mapDistrictSweifieh', ListingMapPoint(3196, 3586)),
  ('mapDistrictJabalAmman', ListingMapPoint(3196, 3592)),
  ('mapDistrictDabouq', ListingMapPoint(3200, 3582)),
];

class _MapProjection {
  _MapProjection(this.size, {this.zoom = 1, this.origin = Offset.zero});
  final Size size;
  final double zoom;
  final Offset origin;
  Offset get center => (size.center(Offset.zero) - origin) * zoom;
  double get scale => math.min(size.width / 4.9, size.height / 4.75) * zoom;
  static const _longitudeScale = 0.854;
  double get pixelsPerKm => scale / 111.195;
  int get stepKm => [
    1,
    2,
    5,
    10,
    20,
    50,
    100,
    200,
  ].firstWhere((km) => km * pixelsPerKm >= 42, orElse: () => 200);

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

const _amman = ListingMapPoint(3195, 3591);

class _RegionPainter extends CustomPainter {
  const _RegionPainter(this.projection, this.colors, this.radius);
  final _MapProjection projection;
  final ColorScheme colors;
  final ListingRadius? radius;

  @override
  void paint(Canvas canvas, Size size) {
    final boundary = _outline(projection);
    _drawArea(canvas, size, boundary);
  }

  Path _outline(_MapProjection projection) {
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
    return boundary;
  }

  void _drawArea(Canvas canvas, Size size, Path boundary) {
    canvas.drawPath(boundary, Paint()..color = colors.surface);
    canvas.drawPath(
      boundary,
      Paint()
        ..color = colors.outline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    final step = projection.stepKm * projection.pixelsPerKm;
    final anchor = projection.point(_amman);
    final grid = Paint()
      ..color = colors.outline.withAlpha(46)
      ..strokeWidth = 0.8;
    for (double x = anchor.dx % step; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (double y = anchor.dy % step; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    if (projection.zoom > 4 && radius == null) {
      final rings = Paint()
        ..color = colors.primary.withAlpha(64)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1;
      for (final (_, city) in _referenceCities) {
        final center = projection.point(city);
        if (!(Offset.zero & size).inflate(2 * step).contains(center)) continue;
        canvas.drawCircle(
          center,
          step,
          Paint()..color = colors.primary.withAlpha(15),
        );
        canvas.drawCircle(center, step, rings);
        canvas.drawCircle(center, step * 2, rings);
      }
    }
    if (radius case final area?) {
      final center = projection.point(area.center);
      final distance = projection.pixelsPerKm * area.km;
      canvas.drawCircle(
        center,
        distance,
        Paint()..color = colors.primary.withAlpha(36),
      );
      canvas.drawCircle(
        center,
        distance,
        Paint()
          ..color = colors.primary
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4,
      );
    }
    // The inset uses the visible map center only, never device location.
    if (projection.zoom > 4 && size.width >= 300 && size.height >= 200) {
      const extent = Size(68, 64);
      final inset = _MapProjection(extent);
      final offset =
          projection.origin +
          size.center(Offset.zero) / projection.zoom -
          size.center(Offset.zero);
      final dot =
          inset.center + offset * (inset.scale / _MapProjection(size).scale);
      canvas.save();
      canvas.translate(8, 8);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Offset.zero & extent,
          const Radius.circular(10),
        ),
        Paint()..color = colors.surfaceContainerHigh,
      );
      canvas.drawPath(
        _outline(inset),
        Paint()..color = colors.primary.withAlpha(95),
      );
      if ((Offset.zero & extent).contains(dot)) {
        canvas.drawCircle(dot, 4.5, Paint()..color = colors.surface);
        canvas.drawCircle(dot, 3, Paint()..color = colors.primary);
      }
      canvas.restore();
    }
    for (final (_, city) in _referenceCities) {
      canvas.drawCircle(
        projection.point(city),
        3,
        Paint()..color = colors.outline,
      );
    }
  }

  @override
  bool shouldRepaint(_RegionPainter old) =>
      old.radius != radius ||
      old.colors != colors ||
      old.projection.origin != projection.origin ||
      old.projection.zoom != projection.zoom;
}

/// Null when every nearby position would cover a pin, control or label.
@visibleForTesting
Offset? freeLabelPosition(
  Offset point,
  Size childSize,
  Size size,
  List<Rect> occupied,
) {
  final viewport = Offset.zero & size;
  final preferred = _CityLabel.preferredPosition(point, childSize);
  final nearby = occupied.where(
    (rect) => rect.overlaps(preferred & childSize),
  );
  final candidates = [
    preferred,
    Offset(point.dx - 6 - childSize.width, preferred.dy),
    for (final rect in nearby) ...[
      Offset(rect.right, preferred.dy),
      Offset(rect.left - childSize.width, preferred.dy),
      Offset(point.dx - childSize.width / 2, rect.bottom),
      Offset(point.dx - childSize.width / 2, rect.top - childSize.height),
    ],
  ];
  for (final candidate in candidates) {
    final bounds = candidate & childSize;
    if (viewport.contains(bounds.topLeft) &&
        viewport.contains(bounds.bottomRight) &&
        !occupied.any(bounds.overlaps)) {
      return candidate;
    }
  }
  return null;
}

// Place labels using actual localized text bounds. Moving only the label
// keeps each public pin and its tap target fixed at the projected position.
class _CityLabel extends SingleChildLayoutDelegate {
  const _CityLabel(this.point, this.occupied);
  final Offset point;
  final List<Rect> occupied;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size childSize) =>
      freeLabelPosition(point, childSize, size, occupied) ??
      preferredPosition(point, childSize);

  static Offset preferredPosition(Offset point, Size childSize) =>
      point + Offset(6, -childSize.height / 2);

  @override
  bool shouldRelayout(_CityLabel oldDelegate) =>
      oldDelegate.point != point || oldDelegate.occupied != occupied;
}

class ListingAreaMap extends StatefulWidget {
  const ListingAreaMap({
    super.key,
    this.listings = const [],
    this.selected,
    this.radius,
    this.selectedListingId,
    this.loading = false,
    this.onSelectArea,
    this.onSearchViewport,
    this.onSelectListing,
  });
  final List<PublicListing> listings;
  final ListingMapPoint? selected;
  final ListingRadius? radius;
  final String? selectedListingId;
  final bool loading;
  final ValueChanged<ListingMapPoint>? onSelectArea;
  final ValueChanged<ListingRadius>? onSearchViewport;
  final ValueChanged<PublicListing>? onSelectListing;

  @override
  State<ListingAreaMap> createState() => _ListingAreaMapState();
}

class _ListingAreaMapState extends State<ListingAreaMap> {
  static const _maxZoom = 96.0;
  final _camera = TransformationController();
  Size? _lastSize;
  String? _highlight;
  bool _centerOnLayout = true;
  bool _native = false;

  Iterable<PublicListing> get _publicPins =>
      widget.listings.where((listing) => listing.hasPublicPin);

  @override
  void dispose() {
    _camera.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(ListingAreaMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.listings.firstOrNull?.id != widget.listings.firstOrNull?.id ||
        oldWidget.radius != widget.radius) {
      _highlight = widget.selectedListingId;
      _centerOnLayout = true;
    } else if (oldWidget.selectedListingId != widget.selectedListingId) {
      _highlight = widget.selectedListingId;
      if (widget.selectedListingId != null && _lastSize != null) {
        final match = _publicPins
            .where((l) => l.id == widget.selectedListingId)
            .firstOrNull;
        if (match?.mapPin != null) {
          final currentZoom = _camera.value.getMaxScaleOnAxis();
          final base = _MapProjection(_lastSize!);
          _focus(
            _lastSize!,
            base.point(match!.mapPin!),
            math.max(currentZoom, 8.0),
          );
        }
      }
    }
  }

  void _focus(Size size, Offset target, double zoom) {
    final z = zoom.clamp(1.0, _maxZoom);
    final offset = size.center(Offset.zero) - target * z;
    _camera.value = Matrix4.diagonal3Values(z, z, 1)
      ..setTranslationRaw(
        offset.dx.clamp(size.width * (1 - z), 0.0),
        offset.dy.clamp(size.height * (1 - z), 0.0),
        0,
      );
  }

  void _frame(Size size, ListingMapPoint? target) {
    final base = _MapProjection(size);
    if (target == null) {
      _camera.value = Matrix4.identity();
    } else {
      final visibleKm = widget.radius == null ? 22.0 : widget.radius!.km * 2.6;
      _focus(
        size,
        base.point(target),
        size.shortestSide / (base.pixelsPerKm * visibleKm),
      );
    }
  }

  Future<void> _openListings(List<PublicListing> matches) async {
    setState(() => _highlight = matches.first.id);
    if (matches.length == 1 && widget.onSelectListing != null) {
      widget.onSelectListing!(matches.single);
      return;
    }
    final id = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheet) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheet).height * .7,
          ),
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: matches.length,
            itemBuilder: (_, i) {
              final listing = matches[i];
              return ListTile(
                title: Text(listing.title),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text([?listing.neighborhood, listing.city].join(' · ')),
                    ListingPrices(listing: listing),
                  ],
                ),
                trailing: const DirectionalIcon(Icons.chevron_right),
                onTap: () => Navigator.pop(sheet, listing.id),
              );
            },
          ),
        ),
      ),
    );
    if (!mounted ||
        id == null ||
        !_publicPins.any((listing) => listing.id == id)) {
      return;
    }
    final destination = '/browse/${Uri.encodeComponent(id)}';
    if (GoRouterState.of(context).uri.path != destination) {
      context.push(destination);
    }
  }

  Widget _marker(List<PublicListing> matches) {
    final listing = matches.first;
    final colors = Theme.of(context).colorScheme;
    final activeId = widget.selectedListingId ?? _highlight;
    final active = matches.any((item) => item.id == activeId);
    final single = matches.length == 1;
    final amount = listing.monthlyRentJod ?? listing.salePriceJod;
    final tooltip = single
        ? listing.title
        : context.t('mapListingCount', {'count': matches.length});
    final price = amount == null
        ? null
        : context.t(
            listing.monthlyRentJod == null ? 'mapSaleAmount' : 'mapRentAmount',
            {'amount': ltr(amount)},
          );
    return Tooltip(
      message: tooltip,
      child: TextButton(
        style: TextButton.styleFrom(
          backgroundColor: active ? colors.tertiary : colors.primary,
          foregroundColor: active ? colors.onTertiary : colors.onPrimary,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          shape: StadiumBorder(
            side: BorderSide(
              color: active ? colors.onTertiary : Colors.white.withValues(alpha: 0.75),
              width: active ? 2 : 1,
            ),
          ),
        ),
        onPressed: () => _openListings(matches),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: single
              ? price == null
                    ? const Icon(Icons.location_on_outlined)
                    : Text(price)
              : Text('${matches.length}'),
        ),
      ),
    );
  }

  Iterable<({Rect rect, List<PublicListing> matches})> _markers(
    _MapProjection projection,
  ) sync* {
    final size = projection.size;
    final bounds = Offset.zero & size;
    final width = math.min(132.0, size.width - 8);
    final groups = <Offset, List<PublicListing>>{};
    for (final listing in _publicPins) {
      final point = projection.point(listing.mapPin!);
      if (!bounds.contains(point)) continue;
      final visible = Offset(
        point.dx.clamp(
          width / 2 + 4,
          size.width - width / 2 - (size.width >= 200 ? 62 : 4),
        ),
        point.dy.clamp(24.0, size.height - 24),
      );
      final anchor = groups.keys.firstWhere(
        (other) =>
            (other.dx - visible.dx).abs() < width + 4 &&
            (other.dy - visible.dy).abs() < 52,
        orElse: () => visible,
      );
      (groups[anchor] ??= []).add(listing);
    }
    for (final entry in groups.entries) {
      final matches = entry.value;
      final markerWidth = matches.length == 1 ? width : 48.0;
      yield (
        rect: Rect.fromCenter(
          center: entry.key,
          width: markerWidth,
          height: 48,
        ),
        matches: matches,
      );
    }
  }

  // Districts sit close together. Place them one at a time and leave out a
  // label that has no free space in the current view.
  List<Widget> _districtLabels(_MapProjection p, List<Rect> occupied) {
    final theme = Theme.of(context);
    final style = theme.textTheme.labelSmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.78),
    );
    final taken = [...occupied];
    final labels = <Widget>[];
    for (final (key, district) in _ammanDistricts) {
      final point = p.point(district);
      if (!(Offset.zero & p.size).contains(point)) continue;
      final text = context.t(key);
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: DefaultTextStyle.of(context).style.merge(style).copyWith(
            fontWeight: MediaQuery.boldTextOf(context) ? FontWeight.bold : null,
          ),
        ),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout();
      final size = Size(painter.width.ceilToDouble() + 1, painter.height);
      painter.dispose();
      final position = freeLabelPosition(point, size, p.size, taken);
      if (position == null) continue;
      final bounds = position & size;
      taken.add(bounds.inflate(2));
      labels.add(
        Positioned.fromRect(
          rect: bounds,
          child: IgnorePointer(child: Text(text, style: style, maxLines: 1)),
        ),
      );
    }
    return labels;
  }

  Widget _mapLayer(_MapProjection p) {
    final colors = Theme.of(context).colorScheme;
    final style = Theme.of(context).textTheme.labelMedium;
    final places = Offset.zero & p.size;
    final detail = _publicPins.singleOrNull;
    final markers = _markers(p).toList(growable: false);
    final occupied = [
      for (final marker in markers) marker.rect.inflate(4),
      Rect.fromLTWH(p.size.width - 60, 4, 56, 152),
    ];
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapUp: widget.onSelectArea == null
          ? null
          : (tap) {
              final point = p.areaAt(tap.localPosition);
              if (point != null) widget.onSelectArea!(point);
            },
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(painter: _RegionPainter(p, colors, widget.radius)),
          for (final (key, city) in _referenceCities)
            if (places.contains(p.point(city)) &&
                !(p.zoom >= 8 && detail == null && key == 'mapCityAmman'))
              IgnorePointer(
                child: CustomSingleChildLayout(
                  delegate: _CityLabel(p.point(city), occupied),
                  child: Text(
                    context.t(key),
                    style: style?.copyWith(color: colors.onSurfaceVariant),
                  ),
                ),
              ),
          if (p.zoom >= 8 && detail == null) ..._districtLabels(p, occupied),
          for (final marker in markers)
            Positioned.fromRect(
              rect: marker.rect,
              child: _marker(marker.matches),
            ),
          if (detail?.neighborhood case final label?)
            if (p.zoom > 4 && places.contains(p.point(detail!.mapPin!)))
              Positioned(
                top: p.point(detail.mapPin!).dy - 60,
                width: 140,
                left: p.point(detail.mapPin!).dx - 70,
                child: IgnorePointer(
                  child: Text(
                    label,
                    style: style,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
          if (widget.selected case final point?)
            Positioned(
              left: p.point(point).dx - 18,
              top: p.point(point).dy - 34,
              child: IgnorePointer(
                child: Icon(Icons.place, size: 36, color: colors.primary),
              ),
            ),
        ],
      ),
    );
  }

  ListingRadius? _viewportRadius(Size size, Matrix4 matrix) {
    final zoom = matrix.getMaxScaleOnAxis();
    if (zoom <= 1.05) return null;
    final topLeft = _camera.toScene(Offset.zero);
    final projection = _MapProjection(size, zoom: zoom, origin: topLeft);
    final center = projection.areaAt(size.center(Offset.zero));
    if (center == null) return null;
    final halfSpanKm =
        (math.min(size.width, size.height) / 2) / projection.pixelsPerKm;
    final km = halfSpanKm.round().clamp(1, 100);
    return ListingRadius(center, km);
  }

  Widget _controls(Size size, double zoom) {
    void zoomBy(double factor) =>
        _focus(size, _camera.toScene(size.center(Offset.zero)), zoom * factor);
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            constraints: const BoxConstraints.tightFor(width: 48, height: 48),
            tooltip: context.t(zoom > 1 ? 'mapShowJordan' : 'mapFocusAmman'),
            icon: Icon(zoom > 1 ? Icons.public : Icons.location_city_outlined),
            onPressed: () => _frame(size, zoom > 1 ? null : _amman),
          ),
          if (size.height >= 160) ...[
            IconButton(
              constraints: const BoxConstraints.tightFor(width: 48, height: 48),
              tooltip: context.t('mapZoomIn'),
              icon: const Icon(Icons.add),
              onPressed: zoom >= _maxZoom ? null : () => zoomBy(2),
            ),
            IconButton(
              constraints: const BoxConstraints.tightFor(width: 48, height: 48),
              tooltip: context.t('mapZoomOut'),
              icon: const Icon(Icons.remove),
              onPressed: zoom <= 1 ? null : () => zoomBy(.5),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const nativeEnabled = bool.fromEnvironment('AJERNI_NATIVE_MAP');
    if (nativeEnabled && widget.onSearchViewport != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          children: [
            Positioned.fill(
              child: _native
                  ? ListingsMapView(
                      listings: _publicPins.toList(),
                      radius: widget.radius,
                      selectedListingId: widget.selectedListingId ?? _highlight,
                      loading: widget.loading,
                      onOpen: _openListings,
                      onSearch: widget.onSearchViewport,
                    )
                  : _offline(context),
            ),
            Positioned(
              top: _native ? 8 : 164,
              right: 8,
              child: IconButton.filledTonal(
                tooltip: context.t(_native ? 'mapShowJordan' : 'mapShowMap'),
                icon: Icon(_native ? Icons.public : Icons.layers_outlined),
                onPressed: () => setState(() {
                  _native = !_native;
                  _centerOnLayout = true;
                }),
              ),
            ),
          ],
        ),
      );
    }
    return _offline(context);
  }

  Widget _offline(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: ColoredBox(
        color: colors.primaryContainer.withAlpha(130),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final size = constraints.biggest;
            if (size.shortestSide < 60) return const SizedBox.shrink();
            if (_centerOnLayout || _lastSize != size) {
              _lastSize = size;
              _centerOnLayout = false;
              final point =
                  widget.radius?.center ??
                  widget.selected ??
                  _publicPins.singleOrNull?.mapPin;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted && size == _lastSize) _frame(size, point);
              });
            }
            return Stack(
              children: [
                Positioned.fill(
                  child: InteractiveViewer.builder(
                    transformationController: _camera,
                    maxScale: _maxZoom,
                    builder: (context, view) {
                      final width = view.point1.x - view.point0.x;
                      final origin = Offset(view.point0.x, view.point0.y);
                      final zoom = size.width / width;
                      final p = _MapProjection(
                        size,
                        zoom: zoom,
                        origin: origin,
                      );
                      // Paint the visible area in screen pixels. Text and tap targets
                      // retain their size while the projection changes under them.
                      return SizedBox.fromSize(
                        size: size,
                        child: Stack(
                          children: [
                            Positioned(
                              left: origin.dx,
                              top: origin.dy,
                              width: width,
                              height: size.height / zoom,
                              child: FittedBox(
                                fit: BoxFit.fill,
                                child: SizedBox.fromSize(
                                  size: size,
                                  child: _mapLayer(p),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                if (widget.loading)
                  const Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: LinearProgressIndicator(),
                  ),
                Positioned(
                  top: 8,
                  right: 8,
                  child: ValueListenableBuilder<Matrix4>(
                    valueListenable: _camera,
                    builder: (context, matrix, _) =>
                        _controls(size, matrix.getMaxScaleOnAxis()),
                  ),
                ),
                if (widget.onSearchViewport case final onSearch?)
                  Positioned(
                    top: 8,
                    left: 8,
                    child: ValueListenableBuilder<Matrix4>(
                      valueListenable: _camera,
                      builder: (context, matrix, _) {
                        final area = _viewportRadius(size, matrix);
                        if (area == null) return const SizedBox.shrink();
                        return FilledButton.tonalIcon(
                          style: FilledButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                          ),
                          onPressed: () => onSearch(area),
                          icon: const Icon(Icons.travel_explore, size: 16),
                          label: Text(context.t('mapSearchThisArea')),
                        );
                      },
                    ),
                  ),
                Positioned(
                  left: 8,
                  bottom: 6,
                  child: IgnorePointer(
                    child: ValueListenableBuilder<Matrix4>(
                      valueListenable: _camera,
                      builder: (context, matrix, _) {
                        final p = _MapProjection(
                          size,
                          zoom: matrix.getMaxScaleOnAxis(),
                        );
                        return DecoratedBox(
                          decoration: BoxDecoration(
                            color: colors.surface.withAlpha(220),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: p.pixelsPerKm * p.stepKm,
                                  height: 2,
                                  color: colors.onSurfaceVariant,
                                ),
                                Text(
                                  context.t('mapRadiusDistance', {
                                    'km': p.stepKm,
                                  }),
                                  style: Theme.of(context).textTheme.labelSmall,
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                const Positioned(
                  right: 8,
                  bottom: 6,
                  child: IgnorePointer(
                    child: Text(
                      'Natural Earth',
                      style: TextStyle(fontSize: 10),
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
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: dark ? context.surfaces.page : AppColors.sand,
      appBar: GlassAppBar(title: context.t('mapChooseArea')),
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
}
