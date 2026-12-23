import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yandex_mapkit/yandex_mapkit.dart';

import '../models/rink_models.dart';
import '../services/api_service.dart';
import '../theme/winter_theme.dart';
import '../widgets/rink_bottom_sheet.dart';
import '../widgets/snowfall_overlay.dart';
import '../widgets/winter_widgets.dart';
import 'add_rink_screen.dart';
import 'admin_screen.dart';

enum _SortMode { distance, price, name }

class _MajorCity {
  final String name;
  final String addressKeyword;
  final double lat;
  final double lon;
  final double radiusKm;

  const _MajorCity({
    required this.name,
    required this.addressKeyword,
    required this.lat,
    required this.lon,
    required this.radiusKm,
  });
}

class HomeShell extends StatefulWidget {
  final bool isDarkTheme;
  final ValueChanged<bool> onThemeChanged;

  const HomeShell({
    super.key,
    required this.isDarkTheme,
    required this.onThemeChanged,
  });

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final ApiService _api = ApiService();
  final TextEditingController _searchController = TextEditingController();

  YandexMapController? _mapController;

  BitmapDescriptor? _pinOutdoor;
  BitmapDescriptor? _pinIndoor;
  BitmapDescriptor? _pinFree;
  final Map<int, BitmapDescriptor> _clusterCache = {};

  List<RinkSummary> _rinks = [];
  final Set<int> _favoriteIds = {};
  String? _selectedIceType;
  bool _freeOnly = false;
  bool _isLoading = false;
  bool _isOpeningSheet = false;
  _SortMode _sortMode = _SortMode.distance;


  int _currentTab = 0;
  bool _snowEnabled = true;

  static const _moscowCenter = Point(latitude: 55.7558, longitude: 37.6176);
  static const double _nearbyRadiusKm = 150.0;
  static const int _maxNearbyRinks = 8;
  static const double _overviewZoomThreshold = 7.5;

  static const List<_MajorCity> _majorCities = [
    _MajorCity(
      name: 'Москва',
      addressKeyword: 'москва',
      lat: 55.7558,
      lon: 37.6176,
      radiusKm: 45.0,
    ),
    _MajorCity(
      name: 'Санкт-Петербург',
      addressKeyword: 'санкт-петербург',
      lat: 59.9343,
      lon: 30.3351,
      radiusKm: 35.0,
    ),
    _MajorCity(
      name: 'Воронеж',
      addressKeyword: 'воронеж',
      lat: 51.6608,
      lon: 39.2003,
      radiusKm: 25.0,
    ),
    _MajorCity(
      name: 'Волгоград',
      addressKeyword: 'волгоград',
      lat: 48.7080,
      lon: 44.5133,
      radiusKm: 35.0,
    ),
    _MajorCity(
      name: 'Краснодар',
      addressKeyword: 'краснодар',
      lat: 45.0355,
      lon: 38.9753,
      radiusKm: 25.0,
    ),
    _MajorCity(
      name: 'Ростов-на-Дону',
      addressKeyword: 'ростов-на-дону',
      lat: 47.2357,
      lon: 39.7015,
      radiusKm: 25.0,
    ),
    _MajorCity(
      name: 'Нижний Новгород',
      addressKeyword: 'нижний новгород',
      lat: 56.2965,
      lon: 43.9361,
      radiusKm: 25.0,
    ),
    _MajorCity(
      name: 'Самара',
      addressKeyword: 'самара',
      lat: 53.1959,
      lon: 50.1002,
      radiusKm: 25.0,
    ),
    _MajorCity(
      name: 'Казань',
      addressKeyword: 'казань',
      lat: 55.7961,
      lon: 49.1064,
      radiusKm: 25.0,
    ),
    _MajorCity(
      name: 'Пермь',
      addressKeyword: 'пермь',
      lat: 58.0105,
      lon: 56.2502,
      radiusKm: 25.0,
    ),
    _MajorCity(
      name: 'Екатеринбург',
      addressKeyword: 'екатеринбург',
      lat: 56.8389,
      lon: 60.6057,
      radiusKm: 25.0,
    ),
    _MajorCity(
      name: 'Новосибирск',
      addressKeyword: 'новосибирск',
      lat: 55.0084,
      lon: 82.9357,
      radiusKm: 25.0,
    ),
    _MajorCity(
      name: 'Владивосток',
      addressKeyword: 'владивосток',
      lat: 43.1155,
      lon: 131.8855,
      radiusKm: 25.0,
    ),
  ];

  Point _referencePoint = _moscowCenter;
  bool _hasUserLocation = false;
  double _currentZoom = 10.8;

  Point _mapCenterPoint = _moscowCenter;
  VisibleRegion? _visibleRegion;
  bool _useMapRegion = false;
  bool _trackNextAppCameraMove = false;

 
  Point get _activeCityPoint =>
      _useMapRegion ? _mapCenterPoint : _referencePoint;

 
  bool get _isOverviewMode =>
      _useMapRegion && _currentZoom < _overviewZoomThreshold;

 
  bool get _isViewingOtherArea {
    if (!_useMapRegion) return false;
    if (_isOverviewMode) return true;
    return _haversineKm(
          _mapCenterPoint.latitude,
          _mapCenterPoint.longitude,
          _referencePoint.latitude,
          _referencePoint.longitude,
        ) >
        15.0;
  }

  Timer? _searchDebounce;
  int _adminTapCount = 0;
  DateTime? _lastAdminTap;

  @override
  void initState() {
    super.initState();
    _initPinsAndData();
    _detectInitialUserLocation();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _showMessage(String text) {
    final ctx = _scaffoldKey.currentContext ?? context;
    if (!ctx.mounted) return;
    ScaffoldMessenger.of(ctx)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  static double _haversineKm(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const earthRadiusKm = 6371.0;
    final dLat = (lat2 - lat1) * math.pi / 180.0;
    final dLon = (lon2 - lon1) * math.pi / 180.0;
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1 * math.pi / 180.0) *
            math.cos(lat2 * math.pi / 180.0) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    return earthRadiusKm * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }

  static double _lonDelta(double lon, double centerLon) {
    return ((lon - centerLon + 540.0) % 360.0) - 180.0;
  }

  double _distanceTo(double lat, double lon) {
    return _haversineKm(
      _referencePoint.latitude,
      _referencePoint.longitude,
      lat,
      lon,
    );
  }

  bool _isRinkInVisibleRegion(RinkSummary rink, VisibleRegion region) {
    final lats = [
      region.topLeft.latitude,
      region.topRight.latitude,
      region.bottomLeft.latitude,
      region.bottomRight.latitude,
    ];
    final minLat = lats.reduce(math.min);
    final maxLat = lats.reduce(math.max);

    if (rink.lat < minLat || rink.lat > maxLat) {
      return false;
    }

   
    if (_currentZoom <= 2.2) {
      return true;
    }

    final centerLon = _mapCenterPoint.longitude;
    final deltas = [
      _lonDelta(region.topLeft.longitude, centerLon),
      _lonDelta(region.topRight.longitude, centerLon),
      _lonDelta(region.bottomLeft.longitude, centerLon),
      _lonDelta(region.bottomRight.longitude, centerLon),
    ];
    final minDelta = deltas.reduce(math.min);
    final maxDelta = deltas.reduce(math.max);

    final rinkDelta = _lonDelta(rink.lon, centerLon);
    return rinkDelta >= minDelta && rinkDelta <= maxDelta;
  }

  Future<void> _updateVisibleRegion({required bool markAsMapRegion}) async {
    final controller = _mapController;
    if (controller == null) return;
    try {
      final region = await controller.getVisibleRegion();
      if (!mounted) return;
      setState(() {
        _visibleRegion = region;
        if (markAsMapRegion) {
          _useMapRegion = true;
        }
      });
    } catch (_) {
      if (mounted && markAsMapRegion) {
        setState(() => _useMapRegion = true);
      }
    }
  }

 
  _MajorCity? _detectCurrentMajorCity() {
    if (_isOverviewMode) {
      return null;
    }

    final anchor = _activeCityPoint;
    _MajorCity? matched;
    double bestDist = double.infinity;

    for (final city in _majorCities) {
      final dist = _haversineKm(
        anchor.latitude,
        anchor.longitude,
        city.lat,
        city.lon,
      );
      if (dist <= city.radiusKm && dist < bestDist) {
        bestDist = dist;
        matched = city;
      }
    }
    return matched;
  }

 
  List<RinkSummary> _getCatalogRinks() {
    if (_searchController.text.trim().isNotEmpty) {
      return List<RinkSummary>.from(_rinks);
    }

    if (_isOverviewMode) {
      final region = _visibleRegion;
      if (region == null) {
        return List<RinkSummary>.from(_rinks);
      }
      return _rinks.where((r) => _isRinkInVisibleRegion(r, region)).toList();
    }

    final city = _detectCurrentMajorCity();
    if (city != null) {
      return _rinks.where((r) {
        final byAddress = r.address.toLowerCase().contains(city.addressKeyword);
        final byRadius =
            _haversineKm(r.lat, r.lon, city.lat, city.lon) <= city.radiusKm;
        return byAddress || byRadius;
      }).toList();
    }

    final anchor = _activeCityPoint;
    double distFromAnchor(RinkSummary r) => _haversineKm(
          anchor.latitude,
          anchor.longitude,
          r.lat,
          r.lon,
        );

    final byDistance = List<RinkSummary>.from(_rinks)
      ..sort((a, b) => distFromAnchor(a).compareTo(distFromAnchor(b)));

    final withinRadius = byDistance
        .where((r) => distFromAnchor(r) <= _nearbyRadiusKm)
        .toList();

    if (withinRadius.isNotEmpty) {
      return withinRadius.take(_maxNearbyRinks).toList();
    }
    return byDistance.take(_maxNearbyRinks).toList();
  }

  Future<void> _detectInitialUserLocation() async {
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return;
      }

      final pos = await Geolocator.getCurrentPosition()
          .timeout(const Duration(seconds: 6));
      if (!mounted) return;

      final pt = Point(latitude: pos.latitude, longitude: pos.longitude);
      setState(() {
        _referencePoint = pt;
        _mapCenterPoint = pt;
        _visibleRegion = null;
        _hasUserLocation = true;
        _useMapRegion = false;
        _trackNextAppCameraMove = false;
      });

      final isInsideRussia = pos.latitude >= 41.0 &&
          pos.latitude <= 82.0 &&
          pos.longitude >= 19.0 &&
          pos.longitude <= 180.0;
      if (isInsideRussia) {
        await _mapController?.moveCamera(
          CameraUpdate.newCameraPosition(
            CameraPosition(target: pt, zoom: 11.2),
          ),
          animation: const MapAnimation(
            type: MapAnimationType.smooth,
            duration: 0.6,
          ),
        );
      }
    } catch (_) {
     
    }
  }

  Future<void> _initPinsAndData() async {
    _pinOutdoor = await _buildPinDescriptor(
      fill: WinterColors.twilightSlate,
      ring: Colors.white,
      center: WinterColors.iceBlueSoft,
    );
    _pinIndoor = await _buildPinDescriptor(
      fill: WinterColors.iceBlue,
      ring: Colors.white,
      center: Colors.white,
    );
    _pinFree = await _buildPinDescriptor(
      fill: WinterColors.nightSurface,
      ring: WinterColors.warmGold,
      center: WinterColors.warmGold,
    );
    await _loadRinks();
  }

  Future<BitmapDescriptor> _buildPinDescriptor({
    required Color fill,
    required Color ring,
    required Color center,
  }) async {
    const size = 82.0;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    const c = Offset(size / 2, size / 2);

    canvas.drawCircle(
      const Offset(size / 2, size / 2 + 4),
      26,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.35)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    canvas.drawCircle(c, 25, Paint()..color = ring);
    canvas.drawCircle(c, 20, Paint()..color = fill);
    canvas.drawCircle(c, 6.5, Paint()..color = center);

    final img =
        await recorder.endRecording().toImage(size.toInt(), size.toInt());
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    return BitmapDescriptor.fromBytes(data!.buffer.asUint8List());
  }

  Future<BitmapDescriptor> _buildClusterDescriptor(int count) async {
    if (_clusterCache.containsKey(count)) {
      return _clusterCache[count]!;
    }
    const size = 96.0;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    const c = Offset(size / 2, size / 2);

    canvas.drawCircle(
      c,
      38,
      Paint()
        ..color = WinterColors.iceBlue.withValues(alpha: 0.32)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
    canvas.drawCircle(c, 32, Paint()..color = Colors.white);
    canvas.drawCircle(c, 27, Paint()..color = WinterColors.nightSurface);

    final tp = TextPainter(
      text: TextSpan(
        text: count > 99 ? '99+' : '$count',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 24,
          fontWeight: FontWeight.w800,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    tp.paint(canvas, Offset((size - tp.width) / 2, (size - tp.height) / 2));

    final img =
        await recorder.endRecording().toImage(size.toInt(), size.toInt());
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    final descriptor = BitmapDescriptor.fromBytes(data!.buffer.asUint8List());
    _clusterCache[count] = descriptor;
    return descriptor;
  }

  Future<void> _loadRinks() async {
    setState(() => _isLoading = true);
    try {
      final data = await _api.getApprovedRinks(
        search: _searchController.text,
        iceType: _selectedIceType,
        freeOnly: _freeOnly,
      );
      if (mounted) {
        setState(() => _rinks = data);
      }
    } catch (e) {
      if (mounted) {
        _showMessage('Не удалось загрузить катки: $e');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _onSearchChanged(String _) {
    setState(() {});
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 320), _loadRinks);
  }

  void _toggleFavorite(int rinkId) {
    setState(() {
      if (_favoriteIds.contains(rinkId)) {
        _favoriteIds.remove(rinkId);
      } else {
        _favoriteIds.add(rinkId);
      }
    });
  }

  Future<void> _openRinkCard(int rinkId) async {
    if (_isOpeningSheet) return;
    _isOpeningSheet = true;
    try {
      final detail = await _api.getRinkDetail(rinkId);
      if (!mounted) return;
      final dist = _distanceTo(detail.lat, detail.lon);
      final sheetCtx = _scaffoldKey.currentContext ?? context;
      if (!sheetCtx.mounted) return;

      await showModalBottomSheet<void>(
        context: sheetCtx,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => RinkBottomSheet(
          rink: detail,
          distanceKm: dist,
          isFavorite: _favoriteIds.contains(detail.id),
          onToggleFavorite: () => _toggleFavorite(detail.id),
        ),
      );
    } catch (e) {
      if (mounted) {
        _showMessage('Не удалось открыть карточку катка: $e');
      }
    } finally {
      _isOpeningSheet = false;
    }
  }

  Future<void> _zoomIn() async {
    _trackNextAppCameraMove = true;
    await _mapController?.moveCamera(
      CameraUpdate.zoomIn(),
      animation:
          const MapAnimation(type: MapAnimationType.smooth, duration: 0.25),
    );
  }

  Future<void> _zoomOut() async {
    _trackNextAppCameraMove = true;
    await _mapController?.moveCamera(
      CameraUpdate.zoomOut(),
      animation:
          const MapAnimation(type: MapAnimationType.smooth, duration: 0.25),
    );
  }

  Future<void> _moveToCurrentCityCenter() async {
    final city = _detectCurrentMajorCity();
    final target = city != null
        ? Point(latitude: city.lat, longitude: city.lon)
        : _moscowCenter;
    _trackNextAppCameraMove = true;
    await _mapController?.moveCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(target: target, zoom: 11.0),
      ),
      animation:
          const MapAnimation(type: MapAnimationType.smooth, duration: 0.55),
    );
  }

  Future<void> _moveToUserLocation() async {
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      if (mounted) {
        _showMessage('Разрешите доступ к геолокации');
      }
      return;
    }

    final pos = await Geolocator.getCurrentPosition();
    final pt = Point(latitude: pos.latitude, longitude: pos.longitude);
    setState(() {
      _referencePoint = pt;
      _mapCenterPoint = pt;
      _visibleRegion = null;
      _hasUserLocation = true;
      _useMapRegion = false;
      _trackNextAppCameraMove = false;
    });
    await _mapController?.moveCamera(
      CameraUpdate.newCameraPosition(CameraPosition(target: pt, zoom: 13.5)),
      animation:
          const MapAnimation(type: MapAnimationType.smooth, duration: 0.65),
    );
  }

  void _resetToUserLocation() {
    setState(() {
      _useMapRegion = false;
      _trackNextAppCameraMove = false;
      _visibleRegion = null;
      _mapCenterPoint = _referencePoint;
    });
    _mapController?.moveCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(target: _referencePoint, zoom: 11.0),
      ),
      animation: const MapAnimation(
        type: MapAnimationType.smooth,
        duration: 0.5,
      ),
    );
  }

  Future<void> _focusRinkOnMap(RinkSummary rink, {bool openSheet = true}) async {
    FocusScope.of(context).unfocus();
    _trackNextAppCameraMove = false;
    setState(() => _currentTab = 0);
    await _mapController?.moveCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(
          target: Point(latitude: rink.lat, longitude: rink.lon),
          zoom: 15.2,
        ),
      ),
      animation:
          const MapAnimation(type: MapAnimationType.smooth, duration: 0.65),
    );
    if (openSheet) {
      await _openRinkCard(rink.id);
    }
  }

  Future<void> _findNearestRink() async {
    if (_rinks.isEmpty) {
      _showMessage('По текущим фильтрам катков не найдено');
      return;
    }
    final sorted = _sortList(_rinks, forceSort: _SortMode.distance);
    final nearest = sorted.first;
    await _focusRinkOnMap(nearest);
    if (mounted) {
      final km = _distanceTo(nearest.lat, nearest.lon).toStringAsFixed(1);
      _showMessage('Ближайший каток: ${nearest.name} ($km км)');
    }
  }

  Future<void> _pickRandomRink() async {
    final localPool = _getCatalogRinks();
    final pool = localPool.isNotEmpty ? localPool : _rinks;
    if (pool.isEmpty) {
      _showMessage('По текущим фильтрам катков не найдено');
      return;
    }
    final chosen = pool[math.Random().nextInt(pool.length)];
    await _focusRinkOnMap(chosen);
  }

  List<RinkSummary> _sortList(
    List<RinkSummary> source, {
    _SortMode? forceSort,
  }) {
    final mode = forceSort ?? _sortMode;
    final list = List<RinkSummary>.from(source);
    list.sort((a, b) {
      switch (mode) {
        case _SortMode.distance:
          return _distanceTo(a.lat, a.lon).compareTo(_distanceTo(b.lat, b.lon));
        case _SortMode.price:
          final pa = a.minPrice ?? 999999;
          final pb = b.minPrice ?? 999999;
          return pa.compareTo(pb);
        case _SortMode.name:
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      }
    });
    return list;
  }

  List<MapObject> _buildMapObjects() {
    if (_pinOutdoor == null || _pinIndoor == null || _pinFree == null) {
      return [];
    }

    final placemarks = _rinks.map((rink) {
      final icon = rink.isFree
          ? _pinFree!
          : (rink.iceType == 'indoor' ? _pinIndoor! : _pinOutdoor!);

      return PlacemarkMapObject(
        mapId: MapObjectId('rink_${rink.id}'),
        point: Point(latitude: rink.lat, longitude: rink.lon),
        opacity: 1.0,
        consumeTapEvents: true,
        icon: PlacemarkIcon.single(
          PlacemarkIconStyle(image: icon, scale: 0.95),
        ),
        onTap: (_, _) => _openRinkCard(rink.id),
      );
    }).toList();

    return [
      ClusterizedPlacemarkCollection(
        mapId: const MapObjectId('russia_rinks_clusters'),
        radius: 46,
        minZoom: 15,
        onClusterAdded: (_, Cluster cluster) async {
          final clusterIcon = await _buildClusterDescriptor(cluster.size);
          return cluster.copyWith(
            appearance: cluster.appearance.copyWith(
              opacity: 1.0,
              icon: PlacemarkIcon.single(
                PlacemarkIconStyle(image: clusterIcon, scale: 0.95),
              ),
            ),
          );
        },
        onClusterTap: (_, Cluster cluster) async {
          _trackNextAppCameraMove = true;
          await _mapController?.moveCamera(
            CameraUpdate.newCameraPosition(
              CameraPosition(
                target: cluster.appearance.point,
                zoom: (_currentZoom + 2.0).clamp(11.0, 16.5),
              ),
            ),
            animation: const MapAnimation(
              type: MapAnimationType.smooth,
              duration: 0.4,
            ),
          );
        },
        placemarks: placemarks,
      ),
    ];
  }

  void _resetFilters() {
    setState(() {
      _selectedIceType = null;
      _freeOnly = false;
      _searchController.clear();
    });
    _loadRinks();
  }

  // ==================== СКРЫТЫЙ ВХОД МОДЕРАТОРА (5 ТАПОВ) ====================

  Future<void> _onSecretAdminTap() async {
    final now = DateTime.now();
    if (_lastAdminTap == null ||
        now.difference(_lastAdminTap!) > const Duration(milliseconds: 1200)) {
      _adminTapCount = 1;
    } else {
      _adminTapCount++;
    }
    _lastAdminTap = now;

    if (_adminTapCount >= 5) {
      _adminTapCount = 0;
      _lastAdminTap = null;

      _api.logoutAdmin();

      final authorized = await _showAdminPasswordDialog();
      if (authorized == true && mounted) {
        await Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => AdminScreen(api: _api)),
        );
        _api.logoutAdmin();
        if (mounted) _loadRinks();
      }
    }
  }

  Future<bool?> _showAdminPasswordDialog() {
    final p = WinterPalette.of(context);
    final dialogContext = _scaffoldKey.currentContext ?? context;
    String password = '';
    bool obscure = true;
    bool isChecking = false;
    String? errorText;

    return showDialog<bool>(
      context: dialogContext,
      barrierDismissible: true,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            Future<void> submit() async {
              final pwd = password.trim();
              if (pwd.isEmpty) {
                setDialogState(() => errorText = 'Введите пароль');
                return;
              }

              setDialogState(() {
                isChecking = true;
                errorText = null;
              });

              try {
                await _api.adminLogin(pwd);
                if (dialogCtx.mounted) {
                  Navigator.of(dialogCtx).pop(true);
                }
              } catch (e) {
                final msg = e.toString();
                setDialogState(() {
                  isChecking = false;
                  errorText = msg.contains('401')
                      ? 'Неверный пароль администратора'
                      : 'Ошибка подключения к серверу';
                });
              }
            }

            return AlertDialog(
              backgroundColor: p.cardBg,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
                side: BorderSide(color: p.border),
              ),
              title: Row(
                children: [
                  Icon(Icons.shield_outlined, color: p.accent),
                  const SizedBox(width: 10),
                  Text(
                    'Вход модератора',
                    style: TextStyle(
                      color: p.textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Введите пароль для доступа к модерации катков.',
                    style: TextStyle(color: p.textSecondary, fontSize: 13),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    autofocus: true,
                    obscureText: obscure,
                    style: TextStyle(color: p.textPrimary),
                    onChanged: (v) {
                      password = v;
                      if (errorText != null) {
                        setDialogState(() => errorText = null);
                      }
                    },
                    onSubmitted: (_) {
                      if (!isChecking) submit();
                    },
                    decoration: InputDecoration(
                      labelText: 'Пароль администратора',
                      labelStyle: TextStyle(color: p.textSecondary),
                      errorText: errorText,
                      filled: true,
                      fillColor: p.inputBg,
                      suffixIcon: IconButton(
                        onPressed: () =>
                            setDialogState(() => obscure = !obscure),
                        icon: Icon(
                          obscure
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          color: p.textSecondary,
                          size: 20,
                        ),
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: p.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: p.border),
                      ),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: isChecking
                      ? null
                      : () => Navigator.of(dialogCtx).pop(false),
                  child: Text(
                    'Отмена',
                    style: TextStyle(color: p.textSecondary),
                  ),
                ),
                ElevatedButton(
                  onPressed: isChecking ? null : submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: p.isDark
                        ? WinterColors.warmGold
                        : WinterColors.inkDark,
                    foregroundColor:
                        p.isDark ? WinterColors.inkDark : Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: isChecking
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text(
                          'Войти',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = WinterPalette.of(context);

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: p.scaffoldBg,
      extendBody: _currentTab == 0,
      resizeToAvoidBottomInset: true,
      body: Stack(
        children: [
          IndexedStack(
            index: _currentTab,
            children: [
              _buildMapTab(p),
              _buildCatalogTab(p),
              _buildFavoritesTab(p),
              _buildWinterHubTab(p),
            ],
          ),
          if (_snowEnabled && _currentTab != 0)
            SnowfallOverlay(
              enabled: true,
              isDark: widget.isDarkTheme,
          ),
        ],
      ),
      bottomNavigationBar: _buildUnifiedBottomPanel(p),
    );
  }

  // ==================== СПЛОШНАЯ НИЖНЯЯ ПАНЕЛЬ (4 ВКЛАДКИ) ====================

  Widget _buildUnifiedBottomPanel(WinterPalette p) {
    final bottomSafe = MediaQuery.of(context).padding.bottom;
    final showSearchAndFilters = _currentTab == 0 || _currentTab == 1;
    final catalogCount = _getCatalogRinks().length;

    return Container(
      padding: EdgeInsets.fromLTRB(0, 14, 0, bottomSafe + 8),
      decoration: BoxDecoration(
        color: p.cardBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(
          top: BorderSide(color: p.border, width: 1),
        ),
        boxShadow: [
          BoxShadow(
            color: p.shadowColor,
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            child: showSearchAndFilters
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Container(
                          height: 48,
                          decoration: BoxDecoration(
                            color: p.isDark ? p.elevatedBg : p.scaffoldBg,
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(color: p.border),
                          ),
                          child: Material(
                            type: MaterialType.transparency,
                            child: TextField(
                              controller: _searchController,
                              onChanged: _onSearchChanged,
                              style: TextStyle(
                                color: p.textPrimary,
                                fontSize: 15,
                                fontWeight: FontWeight.w500,
                              ),
                              decoration: InputDecoration(
                                hintText: 'Поиск катков и городов',
                                hintStyle: TextStyle(
                                  color: p.textSecondary,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w400,
                                ),
                                prefixIcon: Padding(
                                  padding:
                                      const EdgeInsets.only(left: 14, right: 6),
                                  child: Icon(
                                    Icons.search_rounded,
                                    color: p.textSecondary,
                                    size: 22,
                                  ),
                                ),
                                prefixIconConstraints: const BoxConstraints(
                                  minWidth: 42,
                                  minHeight: 42,
                                ),
                                suffixIcon: _searchController.text.isNotEmpty
                                    ? IconButton(
                                        icon: Icon(
                                          Icons.close_rounded,
                                          size: 20,
                                          color: p.textSecondary,
                                        ),
                                        onPressed: () {
                                          _searchController.clear();
                                          _loadRinks();
                                        },
                                      )
                                    : null,
                                border: InputBorder.none,
                                contentPadding: const EdgeInsets.symmetric(
                                  vertical: 13,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      _buildFilterChipsRow(p),
                      const SizedBox(height: 12),
                      Divider(height: 1, color: p.divider),
                      const SizedBox(height: 8),
                    ],
                  )
                : const SizedBox.shrink(),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              children: [
                _navItem(
                  p: p,
                  index: 0,
                  icon: Icons.map_outlined,
                  activeIcon: Icons.map_rounded,
                  label: 'Карта',
                ),
                _navItem(
                  p: p,
                  index: 1,
                  icon: Icons.view_list_outlined,
                  activeIcon: Icons.view_list_rounded,
                  label: 'Каталог',
                  badge: catalogCount > 0 ? '$catalogCount' : null,
                ),
                _navItem(
                  p: p,
                  index: 2,
                  icon: Icons.favorite_border_rounded,
                  activeIcon: Icons.favorite_rounded,
                  label: 'Избранное',
                  badge:
                      _favoriteIds.isNotEmpty ? '${_favoriteIds.length}' : null,
                ),
                _navItem(
                  p: p,
                  index: 3,
                  icon: Icons.ac_unit_rounded,
                  activeIcon: Icons.ac_unit_rounded,
                  label: 'Зима+',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _navItem({
    required WinterPalette p,
    required int index,
    required IconData icon,
    required IconData activeIcon,
    required String label,
    String? badge,
  }) {
    final selected = _currentTab == index;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          FocusScope.of(context).unfocus();
          setState(() => _currentTab = index);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: selected
                ? p.accent.withValues(alpha: p.isDark ? 0.14 : 0.12)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Icon(
                    selected ? activeIcon : icon,
                    size: 22,
                    color: selected ? p.accent : p.textSecondary,
                  ),
                  if (badge != null)
                    Positioned(
                      right: -12,
                      top: -5,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: WinterColors.warmGold,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          badge,
                          style: const TextStyle(
                            color: WinterColors.inkDark,
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                label,
                style: TextStyle(
                  color: selected ? p.textPrimary : p.textSecondary,
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFilterChipsRow(WinterPalette p) {
    final allSelected = _selectedIceType == null && !_freeOnly;

    return SizedBox(
      height: 36,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          _winterChip(
            p: p,
            label: 'Все',
            icon: Icons.apps_rounded,
            selected: allSelected,
            onTap: _resetFilters,
          ),
          const SizedBox(width: 8),
          _winterChip(
            p: p,
            label: 'Бесплатные',
            icon: Icons.star_rounded,
            selected: _freeOnly,
            warmAccent: true,
            onTap: () {
              setState(() => _freeOnly = !_freeOnly);
              _loadRinks();
            },
          ),
          const SizedBox(width: 8),
          _winterChip(
            p: p,
            label: 'Крытые',
            icon: Icons.roofing_rounded,
            selected: _selectedIceType == 'indoor',
            onTap: () {
              setState(() => _selectedIceType =
                  _selectedIceType == 'indoor' ? null : 'indoor');
              _loadRinks();
            },
          ),
          const SizedBox(width: 8),
          _winterChip(
            p: p,
            label: 'Иск. лёд',
            icon: Icons.ac_unit_rounded,
            selected: _selectedIceType == 'outdoor_artificial',
            onTap: () {
              setState(() => _selectedIceType =
                  _selectedIceType == 'outdoor_artificial'
                      ? null
                      : 'outdoor_artificial');
              _loadRinks();
            },
          ),
          const SizedBox(width: 8),
          _winterChip(
            p: p,
            label: 'Нат. лёд',
            icon: Icons.park_outlined,
            selected: _selectedIceType == 'outdoor_natural',
            onTap: () {
              setState(() => _selectedIceType =
                  _selectedIceType == 'outdoor_natural'
                      ? null
                      : 'outdoor_natural');
              _loadRinks();
            },
          ),
        ],
      ),
    );
  }

  Widget _winterChip({
    required WinterPalette p,
    required String label,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
    bool warmAccent = false,
  }) {
    final bg = selected
        ? (warmAccent ? WinterColors.warmGold : p.chipSelectedBg)
        : p.elevatedBg;
    final fg = selected
        ? (warmAccent ? WinterColors.inkDark : p.chipSelectedFg)
        : p.textPrimary.withValues(alpha: 0.88);

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? Colors.transparent : p.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: fg),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: fg,
                fontSize: 12.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==================== ВКЛАДКА 1: КАРТА ====================

  Widget _buildMapTab(WinterPalette p) {
    final detectedCity = _detectCurrentMajorCity();
    final visibleCount = _getCatalogRinks().length;

    final String mapSubtitle;
    if (_isLoading) {
      mapSubtitle = 'Обновляем лёд...';
    } else if (_isOverviewMode) {
      mapSubtitle = visibleCount == _rinks.length
          ? 'На карте: ${_rinks.length} площадок'
          : 'В области экрана: $visibleCount из ${_rinks.length}';
    } else if (detectedCity != null) {
      mapSubtitle = '${detectedCity.name} · всего ${_rinks.length} площадок';
    } else {
      mapSubtitle = 'На карте: ${_rinks.length} площадок';
    }

    return Stack(
      children: [
        SafeArea(
          bottom: false,
          child: YandexMap(
            nightModeEnabled: widget.isDarkTheme,
            logoAlignment: const MapAlignment(
              horizontal: HorizontalAlignment.left,
              vertical: VerticalAlignment.top,
            ),
            mapObjects: _buildMapObjects(),
            onCameraPositionChanged: (position, reason, finished) {
              _currentZoom = position.zoom;

           
              final shouldHandle = reason == CameraUpdateReason.gestures ||
                  _trackNextAppCameraMove;
              if (!shouldHandle) return;

              _mapCenterPoint = position.target;
              if (!finished) return;

              _trackNextAppCameraMove = false;
              _updateVisibleRegion(markAsMapRegion: true);
            },
            onMapCreated: (controller) async {
              _mapController = controller;
              await controller.moveCamera(
                CameraUpdate.newCameraPosition(
                  CameraPosition(target: _referencePoint, zoom: 10.8),
                ),
              );
            },
          ),
        ),

   
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 34, 12, 0),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: FrostedGlassBox(
                      borderRadius: 20,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.ac_unit_rounded,
                            color: p.accent,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'КАТКИ РОССИИ',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: p.textPrimary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 2.6,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  mapSubtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: p.textSecondary,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (_isLoading)
                            SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: p.accent,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  AspectRatio(
                    aspectRatio: 1,
                    child: FrostedGlassBox(
                      borderRadius: 20,
                      child: IconButton(
                        tooltip: widget.isDarkTheme
                            ? 'Включить светлую тему'
                            : 'Включить тёмную тему',
                        padding: EdgeInsets.zero,
                        onPressed: () =>
                            widget.onThemeChanged(!widget.isDarkTheme),
                        icon: Icon(
                          widget.isDarkTheme
                              ? Icons.dark_mode
                              : Icons.light_mode,
                          color: p.accent,
                          size: 24,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        Positioned(
          right: 12,
          top: MediaQuery.of(context).size.height * 0.21,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FrostedGlassBox(
                borderRadius: 20,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _mapControlButton(
                      p: p,
                      icon: Icons.add_rounded,
                      tooltip: 'Приблизить',
                      onTap: _zoomIn,
                    ),
                    Container(width: 24, height: 1, color: p.divider),
                    _mapControlButton(
                      p: p,
                      icon: Icons.remove_rounded,
                      tooltip: 'Отдалить',
                      onTap: _zoomOut,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              FrostedGlassBox(
                borderRadius: 20,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _mapControlButton(
                      p: p,
                      icon: Icons.my_location_rounded,
                      tooltip: 'Моё местоположение',
                      accent: _hasUserLocation ? p.accent : null,
                      onTap: _moveToUserLocation,
                    ),
                    Container(width: 24, height: 1, color: p.divider),
                    _mapControlButton(
                      p: p,
                      icon: Icons.near_me_rounded,
                      tooltip: 'Ближайший каток',
                      accent: p.accent,
                      onTap: _findNearestRink,
                    ),
                    Container(width: 24, height: 1, color: p.divider),
                    _mapControlButton(
                      p: p,
                      icon: Icons.location_city_rounded,
                      tooltip: detectedCity != null
                          ? 'Центр: ${detectedCity.name}'
                          : 'Центр Москвы',
                      onTap: _moveToCurrentCityCenter,
                    ),
                    Container(width: 24, height: 1, color: p.divider),
                    _mapControlButton(
                      p: p,
                      icon: Icons.refresh_rounded,
                      tooltip: 'Обновить катки',
                      onTap: _loadRinks,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _mapControlButton({
    required WinterPalette p,
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
    Color? accent,
  }) {
    return SizedBox(
      width: 44,
      height: 44,
      child: IconButton(
        tooltip: tooltip,
        padding: EdgeInsets.zero,
        onPressed: onTap,
        icon: Icon(icon, color: accent ?? p.textPrimary, size: 21),
      ),
    );
  }

  // ==================== ВКЛАДКА 2: КАТАЛОГ ====================

  Widget _buildCatalogTab(WinterPalette p) {
    final hasSearch = _searchController.text.trim().isNotEmpty;
    final detectedCity = _detectCurrentMajorCity();
    final list = _sortList(_getCatalogRinks());

    final String subtitle;
    if (hasSearch) {
      subtitle = 'Поиск по всей России · найдено: ${list.length}';
    } else if (_isOverviewMode) {
      subtitle = list.length == _rinks.length
          ? 'Все видимые на карте · найдено: ${list.length}'
          : 'В видимой области карты · найдено: ${list.length}';
    } else if (detectedCity != null) {
      final suffix = _isViewingOtherArea ? ' (по карте)' : '';
      subtitle = '${detectedCity.name}$suffix · найдено: ${list.length}';
    } else {
      subtitle = _isViewingOtherArea
          ? 'Рядом с областью на карте · найдено: ${list.length}'
          : 'Ближайшие к вам · найдено: ${list.length}';
    }

    return ColoredBox(
      color: p.scaffoldBg,
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'КАТАЛОГ',
                          style: TextStyle(
                            color: p.textPrimary,
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 4.0,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: TextStyle(
                            color: p.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_isViewingOtherArea) ...[
                    Tooltip(
                      message: 'Вернуться к моей геолокации',
                      child: GestureDetector(
                        onTap: _resetToUserLocation,
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: p.cardBg,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: p.border),
                          ),
                          child: Icon(
                            Icons.my_location_rounded,
                            size: 18,
                            color: p.accent,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  PopupMenuButton<_SortMode>(
                    color: p.cardBg,
                    surfaceTintColor: Colors.transparent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(color: p.border),
                    ),
                    initialValue: _sortMode,
                    onSelected: (mode) => setState(() => _sortMode = mode),
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        value: _SortMode.distance,
                        child: Text(
                          'Сначала ближайшие',
                          style: TextStyle(
                            color: p.textPrimary,
                            fontWeight: _sortMode == _SortMode.distance
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                        ),
                      ),
                      PopupMenuItem(
                        value: _SortMode.price,
                        child: Text(
                          'Сначала дешевле',
                          style: TextStyle(
                            color: p.textPrimary,
                            fontWeight: _sortMode == _SortMode.price
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                        ),
                      ),
                      PopupMenuItem(
                        value: _SortMode.name,
                        child: Text(
                          'По алфавиту',
                          style: TextStyle(
                            color: p.textPrimary,
                            fontWeight: _sortMode == _SortMode.name
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: p.cardBg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: p.border),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.sort_rounded,
                            size: 16,
                            color: p.textPrimary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Сортировка',
                            style: TextStyle(
                              fontSize: 12,
                              color: p.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                color: p.accent,
                onRefresh: _loadRinks,
                child: list.isEmpty
                    ? ListView(
                        padding: const EdgeInsets.all(32),
                        children: [
                          const SizedBox(height: 40),
                          Icon(
                            Icons.ac_unit_rounded,
                            size: 48,
                            color: p.textSecondary.withValues(alpha: 0.55),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Катков по выбранным фильтрам нет',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: p.textSecondary),
                          ),
                          const SizedBox(height: 12),
                          Center(
                            child: TextButton(
                              onPressed: _resetFilters,
                              child: const Text('Сбросить фильтры'),
                            ),
                          ),
                        ],
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                        itemCount: list.length,
                        itemBuilder: (_, idx) {
                          final rink = list[idx];
                          return WinterRinkListCard(
                            rink: rink,
                            distanceKm: _distanceTo(rink.lat, rink.lon),
                            isFavorite: _favoriteIds.contains(rink.id),
                            onTapCard: () => _openRinkCard(rink.id),
                            onShowOnMap: () =>
                                _focusRinkOnMap(rink, openSheet: false),
                            onToggleFavorite: () => _toggleFavorite(rink.id),
                          );
                        },
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==================== ВКЛАДКА 3: ИЗБРАННОЕ ====================

  Widget _buildFavoritesTab(WinterPalette p) {
    final favs = _sortList(
      _rinks.where((r) => _favoriteIds.contains(r.id)).toList(),
    );

    return ColoredBox(
      color: p.scaffoldBg,
      child: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'ИЗБРАННОЕ',
                    style: TextStyle(
                      color: p.textPrimary,
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 4.0,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Ваш личный зимний маршрут по России',
                    style: TextStyle(color: p.textSecondary, fontSize: 12),
                  ),
                ],
              ),
            ),
            Expanded(
              child: favs.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 32),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                color: p.elevatedBg,
                                shape: BoxShape.circle,
                                border: Border.all(color: p.border),
                              ),
                              child: Icon(
                                Icons.favorite_border_rounded,
                                size: 42,
                                color: p.accent,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Пока нет сохранённых катков',
                              style: TextStyle(
                                color: p.textPrimary,
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Нажимайте на сердечко в каталоге или на карточке катка, чтобы не потерять любимые места.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: p.textSecondary,
                                fontSize: 13,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                      itemCount: favs.length,
                      itemBuilder: (_, idx) {
                        final rink = favs[idx];
                        return WinterRinkListCard(
                          rink: rink,
                          distanceKm: _distanceTo(rink.lat, rink.lon),
                          isFavorite: true,
                          onTapCard: () => _openRinkCard(rink.id),
                          onShowOnMap: () =>
                              _focusRinkOnMap(rink, openSheet: false),
                          onToggleFavorite: () => _toggleFavorite(rink.id),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  // ==================== ВКЛАДКА 4: ЗИМА+ ====================

  Widget _buildWinterHubTab(WinterPalette p) {
    final freeCount = _rinks.where((r) => r.isFree).length;
    final indoorCount = _rinks.where((r) => r.iceType == 'indoor').length;
    final artificialCount =
        _rinks.where((r) => r.iceType == 'outdoor_artificial').length;
    final naturalCount =
        _rinks.where((r) => r.iceType == 'outdoor_natural').length;

    return ColoredBox(
      color: p.scaffoldBg,
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
          children: [
            Container(
              decoration: BoxDecoration(
                color: p.cardBg,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: p.border, width: 1.1),
                boxShadow: [
                  BoxShadow(
                    color: p.shadowColor,
                    blurRadius: 24,
                    offset: const Offset(0, 12),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const WinterRinkIllustration(
                    height: 155,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(27),
                      bottom: Radius.circular(24),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(22, 20, 22, 22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: _onSecretAdminTap,
                          child: Text(
                            'КАТКИ ДЛЯ ВАС',
                            style: TextStyle(
                              color: p.textPrimary,
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 3.2,
                              height: 1.1,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          width: 48,
                          height: 1.5,
                          color: p.accent.withValues(alpha: 0.72),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Хорошего вам катания',
                          style: TextStyle(
                            color: p.textSecondary,
                            fontSize: 13,
                            letterSpacing: 1.4,
                            fontWeight: FontWeight.w600,
                            height: 1.1,
                          ),
                        ),
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            _miniStat(p, '${_rinks.length}', 'Всего'),
                            const SizedBox(width: 10),
                            _miniStat(p, '$freeCount', 'Бесплатных'),
                            const SizedBox(width: 10),
                            _miniStat(p, '$indoorCount', 'Крытых'),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            _miniStat(p, '$artificialCount', 'Иск. лёд'),
                            const SizedBox(width: 10),
                            _miniStat(p, '$naturalCount', 'Нат. лёд'),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            _hubActionTile(
              p: p,
              icon: Icons.casino_outlined,
              accent: WinterColors.warmGold,
              title: 'Куда поехать сегодня?',
              subtitle: 'Выберем случайный каток рядом с вами и покажем на карте',
              onTap: _pickRandomRink,
            ),
            const SizedBox(height: 10),
            _hubActionTile(
              p: p,
              icon: Icons.near_me_outlined,
              accent: WinterColors.iceBlue,
              title: 'Найти ближайший каток',
              subtitle: _hasUserLocation
                  ? 'Расчёт от вашей текущей геолокации'
                  : 'Включите GPS на карте для точного расчёта',
              onTap: _findNearestRink,
            ),
            const SizedBox(height: 10),
            _hubActionTile(
              p: p,
              icon: Icons.add_location_alt_outlined,
              accent: const Color(0xFF4CAF50),
              title: 'Предложить новый каток',
              subtitle: 'Укажите точку на карте, тарифы и фото (сжатие ≤ 1600 px)',
              onTap: () async {
                final submitted = await Navigator.of(context).push<bool>(
                  MaterialPageRoute(
                    builder: (_) => AddRinkScreen(
                      api: _api,
                      initialPoint: _referencePoint,
                    ),
                  ),
                );
                if (submitted == true) {
                  _loadRinks();
                }
              },
            ),

            const SizedBox(height: 18),
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 8),
              child: Text(
                'АТМОСФЕРА И НАСТРОЙКИ',
                style: TextStyle(
                  color: p.textSecondary,
                  fontSize: 11,
                  letterSpacing: 2.6,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),

            Container(
              decoration: BoxDecoration(
                color: p.cardBg,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: p.border),
              ),
              child: Column(
                children: [
                  SwitchListTile(
                    value: widget.isDarkTheme,
                    activeThumbColor: WinterColors.warmGold,
                    secondary: Icon(
                      widget.isDarkTheme
                          ? Icons.dark_mode_outlined
                          : Icons.light_mode_outlined,
                      color: p.accent,
                    ),
                    title: Text(
                      'Тёмная тема',
                      style: TextStyle(color: p.textPrimary),
                    ),
                    subtitle: Text(
                      widget.isDarkTheme
                          ? 'Ночное оформление приложения и карты'
                          : 'Светлое зимнее оформление и белая карта',
                      style: TextStyle(color: p.textSecondary, fontSize: 12),
                    ),
                    onChanged: widget.onThemeChanged,
                  ),
                  Divider(height: 1, color: p.divider),
                  SwitchListTile(
                    value: _snowEnabled,
                    activeThumbColor: WinterColors.warmGold,
                    secondary: const Icon(
                      Icons.ac_unit_rounded,
                      color: WinterColors.iceBlue,
                    ),
                    title: Text(
                      'Эффект снегопада',
                      style: TextStyle(color: p.textPrimary),
                    ),
                    subtitle: Text(
                      'Лёгкие снежинки и золотые искры на экране',
                      style: TextStyle(color: p.textSecondary, fontSize: 12),
                    ),
                    onChanged: (v) => setState(() => _snowEnabled = v),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _miniStat(WinterPalette p, String value, String label) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          color: p.elevatedBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: p.border),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                color: p.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                color: p.textSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _hubActionTile({
    required WinterPalette p,
    required IconData icon,
    required Color accent,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: p.cardBg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: p.border),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: accent, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: p.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(color: p.textSecondary, fontSize: 12),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: p.textSecondary),
          ],
        ),
      ),
    );
  }
}