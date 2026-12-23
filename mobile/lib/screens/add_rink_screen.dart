import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:yandex_mapkit/yandex_mapkit.dart';

import '../models/rink_models.dart';
import '../services/api_service.dart';
import '../theme/winter_theme.dart';
import '../widgets/winter_widgets.dart';

class AddRinkScreen extends StatefulWidget {
  final ApiService api;
  final Point initialPoint;

  const AddRinkScreen({
    super.key,
    required this.api,
    required this.initialPoint,
  });

  @override
  State<AddRinkScreen> createState() => _AddRinkScreenState();
}

class _AddRinkScreenState extends State<AddRinkScreen> {
  static const int _maxPhotoWidth = 1600;
  static const int _photoQuality = 80;
  static const int _maxPhotosCount = 5;
  static const int _maxPhotoBytes = 5 * 1024 * 1024;

  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _picker = ImagePicker();

  YandexMapController? _miniMapController;
  late Point _selectedPoint;
  bool _locatingUser = false;

  String _iceType = 'outdoor_artificial';
  final List<_EditableTariff> _tariffs = [
    _EditableTariff(title: 'Взрослый билет', price: '500', unit: 'сеанс'),
  ];
  final List<_PickedPhoto> _photos = [];
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _selectedPoint = widget.initialPoint;
    _centerOnUserLocation(requestIfDenied: true);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _addressCtrl.dispose();
    _descCtrl.dispose();
    for (final t in _tariffs) {
      t.dispose();
    }
    super.dispose();
  }

  Future<void> _centerOnUserLocation({bool requestIfDenied = false}) async {
    if (_locatingUser) return;
    setState(() => _locatingUser = true);
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied && requestIfDenied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return;
      }
      final pos = await Geolocator.getCurrentPosition()
          .timeout(const Duration(seconds: 6));
      final pt = Point(latitude: pos.latitude, longitude: pos.longitude);
      if (!mounted) return;
      setState(() => _selectedPoint = pt);
      await _miniMapController?.moveCamera(
        CameraUpdate.newCameraPosition(CameraPosition(target: pt, zoom: 14.5)),
        animation: const MapAnimation(
          type: MapAnimationType.smooth,
          duration: 0.45,
        ),
      );
    } catch (_) {
      
    } finally {
      if (mounted) setState(() => _locatingUser = false);
    }
  }

  Future<void> _pickPhoto(ImageSource source) async {
    if (_photos.length >= _maxPhotosCount) {
      _showSnack('Можно прикрепить не более $_maxPhotosCount фотографий');
      return;
    }

    final file = await _picker.pickImage(
      source: source,
      maxWidth: _maxPhotoWidth.toDouble(),
      imageQuality: _photoQuality,
    );
    if (file == null) return;

    final mime = ApiService.detectAllowedImageMime(file.name) ??
        ApiService.detectAllowedImageMime(file.path);
    if (mime == null) {
      _showSnack('Разрешены только форматы JPEG, PNG и WebP');
      return;
    }

    final sizeBytes = await file.length();
    if (sizeBytes > _maxPhotoBytes) {
      _showSnack('Файл превышает 5 МБ даже после сжатия');
      return;
    }

    setState(() {
      _photos.add(_PickedPhoto(file: file, sizeBytes: sizeBytes));
    });
  }

  Future<void> _openFullScreenMap() async {
    final result = await Navigator.of(context).push<Point>(
      MaterialPageRoute(
        builder: (_) => _MapPointPickerScreen(initialPoint: _selectedPoint),
      ),
    );
    if (result != null && mounted) {
      setState(() => _selectedPoint = result);
      await _miniMapController?.moveCamera(
        CameraUpdate.newCameraPosition(
          CameraPosition(target: result, zoom: 15.0),
        ),
        animation: const MapAnimation(
          type: MapAnimationType.smooth,
          duration: 0.35,
        ),
      );
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    if (_photos.isEmpty) {
      _showSnack('Прикрепите хотя бы 1 фотографию катка');
      return;
    }

    final parsedTariffs = <RinkTariff>[];
    for (final item in _tariffs) {
      final title = item.titleCtrl.text.trim();
      final price = int.tryParse(item.priceCtrl.text.trim());
      final unit = item.unitCtrl.text.trim();
      if (title.isEmpty) continue;
      if (price == null || price < 0) {
        _showSnack('Проверьте цену в тарифе "$title"');
        return;
      }
      parsedTariffs.add(
        RinkTariff(
          title: title,
          price: price,
          unit: unit.isEmpty ? 'сеанс' : unit,
        ),
      );
    }

    setState(() => _isSubmitting = true);
    try {
      await widget.api.submitRink(
        name: _nameCtrl.text,
        address: _addressCtrl.text,
        lat: _selectedPoint.latitude,
        lon: _selectedPoint.longitude,
        iceType: _iceType,
        description: _descCtrl.text,
        tariffs: parsedTariffs,
        photos: _photos.map((p) => p.file).toList(),
      );
      if (!mounted) return;
      _showSnack('Заявка отправлена на модерацию');
      Navigator.of(context).pop(true);
    } catch (e) {
      _showSnack('Ошибка отправки: $e');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  String _formatSize(int bytes) {
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(0)} КБ';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} МБ';
  }

  @override
  Widget build(BuildContext context) {
    final p = WinterPalette.of(context);

    return Scaffold(
      backgroundColor: p.scaffoldBg,
      appBar: AppBar(
        backgroundColor: p.scaffoldBg,
        foregroundColor: p.textPrimary,
        elevation: 0,
        title: const Text(
          'ПРЕДЛОЖИТЬ КАТОК',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            letterSpacing: 2.2,
          ),
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            _sectionTitle(p, 'ОСНОВНАЯ ИНФОРМАЦИЯ'),
            _inputCard(
              p: p,
              child: Column(
                children: [
                  TextFormField(
                    controller: _nameCtrl,
                    style: TextStyle(color: p.textPrimary),
                    decoration: _inputDeco(p, label: 'Название катка *'),
                    validator: (v) => (v == null || v.trim().length < 2)
                        ? 'Введите название'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _addressCtrl,
                    style: TextStyle(color: p.textPrimary),
                    decoration: _inputDeco(p, label: 'Город и адрес *'),
                    validator: (v) => (v == null || v.trim().length < 3)
                        ? 'Введите адрес'
                        : null,
                  ),
                  const SizedBox(height: 12),
               
                  DropdownButtonFormField<String>(
                    initialValue: _iceType,
                    dropdownColor: p.cardBg,
                    style: TextStyle(color: p.textPrimary, fontSize: 15),
                    decoration: _inputDeco(p),
                    items: const [
                      DropdownMenuItem(
                        value: 'outdoor_artificial',
                        child: Text('Открытый · искусственный лёд'),
                      ),
                      DropdownMenuItem(
                        value: 'outdoor_natural',
                        child: Text('Открытый · натуральный лёд'),
                      ),
                      DropdownMenuItem(
                        value: 'indoor',
                        child: Text('Крытый каток'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _iceType = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _descCtrl,
                    minLines: 2,
                    maxLines: 4,
                    style: TextStyle(color: p.textPrimary),
                    decoration: _inputDeco(
                      p,
                      label: 'Описание (режим работы, прокат, раздевалки)',
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 18),
            _sectionTitle(p, 'ТОЧКА НА КАРТЕ'),
            Container(
              height: 220,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: p.border),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(19),
                child: Stack(
                  children: [
                    YandexMap(
                      nightModeEnabled: p.isDark,
                      logoAlignment: const MapAlignment(
                        horizontal: HorizontalAlignment.left,
                        vertical: VerticalAlignment.top,
                      ),
                      gestureRecognizers:
                          <Factory<OneSequenceGestureRecognizer>>{
                        Factory<OneSequenceGestureRecognizer>(
                          () => EagerGestureRecognizer(),
                        ),
                      },
                      onCameraPositionChanged: (pos, _, _) {
                        _selectedPoint = pos.target;
                      },
                      onMapCreated: (ctrl) async {
                        _miniMapController = ctrl;
                        await ctrl.moveCamera(
                          CameraUpdate.newCameraPosition(
                            CameraPosition(target: _selectedPoint, zoom: 14.5),
                          ),
                        );
                      },
                    ),
                 
                    const IgnorePointer(
                      child: Center(
                        child: Padding(
                          padding: EdgeInsets.only(bottom: 32),
                          child: Icon(
                            Icons.location_pin,
                            size: 40,
                            color: WinterColors.warmGold,
                          ),
                        ),
                      ),
                    ),
                 
                    Positioned(
                      top: 10,
                      right: 10,
                      child: GestureDetector(
                        onTap: _openFullScreenMap,
                        child: FrostedGlassBox(
                          borderRadius: 16,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 8,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.open_in_full_rounded,
                                size: 15,
                                color: p.textPrimary,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'На весь экран',
                                style: TextStyle(
                                  color: p.textPrimary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                
                    Positioned(
                      bottom: 10,
                      right: 10,
                      child: FrostedGlassBox(
                        borderRadius: 16,
                        child: SizedBox(
                          width: 40,
                          height: 40,
                          child: IconButton(
                            tooltip: 'Моё местоположение',
                            padding: EdgeInsets.zero,
                            onPressed: () =>
                                _centerOnUserLocation(requestIfDenied: true),
                            icon: _locatingUser
                                ? SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: p.accent,
                                    ),
                                  )
                                : Icon(
                                    Icons.my_location_rounded,
                                    size: 19,
                                    color: p.accent,
                                  ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(child: _sectionTitle(p, 'ТАРИФЫ')),
                TextButton.icon(
                  onPressed: () {
                    setState(() {
                      _tariffs.add(
                        _EditableTariff(title: '', price: '0', unit: 'сеанс'),
                      );
                    });
                  },
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Добавить'),
                ),
              ],
            ),
            _inputCard(
              p: p,
              child: Column(
                children: [
                  for (int i = 0; i < _tariffs.length; i++) ...[
                    if (i > 0) Divider(color: p.divider, height: 22),
                    Row(
                      children: [
                        Expanded(
                          flex: 5,
                          child: TextField(
                            controller: _tariffs[i].titleCtrl,
                            style: TextStyle(color: p.textPrimary, fontSize: 13),
                            decoration: _inputDeco(p, label: 'Название'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 3,
                          child: TextField(
                            controller: _tariffs[i].priceCtrl,
                            keyboardType: TextInputType.number,
                            style: TextStyle(color: p.textPrimary, fontSize: 13),
                            decoration: _inputDeco(p, label: '₽ (0=беспл)'),
                          ),
                        ),
                        IconButton(
                          onPressed: _tariffs.length > 1
                              ? () => setState(() {
                                    _tariffs[i].dispose();
                                    _tariffs.removeAt(i);
                                  })
                              : null,
                          icon: Icon(
                            Icons.delete_outline,
                            size: 20,
                            color: p.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 18),
            _sectionTitle(p, 'ФОТОГРАФИИ (СЖАТИЕ ≤ 1600 PX · 80%)'),
            _inputCard(
              p: p,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _pickPhoto(ImageSource.gallery),
                          icon: const Icon(Icons.photo_library_outlined),
                          label: const Text('Галерея'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _pickPhoto(ImageSource.camera),
                          icon: const Icon(Icons.photo_camera_outlined),
                          label: const Text('Камера'),
                        ),
                      ),
                    ],
                  ),
                  if (_photos.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 96,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _photos.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 10),
                        itemBuilder: (_, idx) {
                          final item = _photos[idx];
                          return Stack(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(14),
                                child: Image.file(
                                  File(item.file.path),
                                  width: 96,
                                  height: 96,
                                  fit: BoxFit.cover,
                                ),
                              ),
                              Positioned(
                                bottom: 4,
                                left: 4,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.72),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    _formatSize(item.sizeBytes),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                top: 4,
                                right: 4,
                                child: GestureDetector(
                                  onTap: () =>
                                      setState(() => _photos.removeAt(idx)),
                                  child: Container(
                                    padding: const EdgeInsets.all(3),
                                    decoration: const BoxDecoration(
                                      color: Colors.black87,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.close,
                                      size: 14,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 24),
            SizedBox(
              height: 54,
              child: ElevatedButton.icon(
                onPressed: _isSubmitting ? null : _submit,
                icon: _isSubmitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.send_rounded),
                label: Text(
                  _isSubmitting
                      ? 'ОТПРАВКА...'
                      : 'ОТПРАВИТЬ НА МОДЕРАЦИЮ',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.4,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: p.isDark
                      ? WinterColors.warmGold
                      : WinterColors.inkDark,
                  foregroundColor:
                      p.isDark ? WinterColors.inkDark : Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(WinterPalette p, String text) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        text,
        style: TextStyle(
          color: p.textSecondary,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 2.0,
        ),
      ),
    );
  }

  Widget _inputCard({required WinterPalette p, required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: p.border),
      ),
      child: child,
    );
  }

  InputDecoration _inputDeco(WinterPalette p, {String? label}) {
    return InputDecoration(
      labelText: label,
      labelStyle: TextStyle(color: p.textSecondary, fontSize: 13),
      filled: true,
      fillColor: p.inputBg,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: p.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: p.border),
      ),
    );
  }
}

class _EditableTariff {
  final TextEditingController titleCtrl;
  final TextEditingController priceCtrl;
  final TextEditingController unitCtrl;

  _EditableTariff({
    required String title,
    required String price,
    required String unit,
  })  : titleCtrl = TextEditingController(text: title),
        priceCtrl = TextEditingController(text: price),
        unitCtrl = TextEditingController(text: unit);

  void dispose() {
    titleCtrl.dispose();
    priceCtrl.dispose();
    unitCtrl.dispose();
  }
}

class _PickedPhoto {
  final XFile file;
  final int sizeBytes;

  const _PickedPhoto({required this.file, required this.sizeBytes});
}


class _MapPointPickerScreen extends StatefulWidget {
  final Point initialPoint;

  const _MapPointPickerScreen({required this.initialPoint});

  @override
  State<_MapPointPickerScreen> createState() => _MapPointPickerScreenState();
}

class _MapPointPickerScreenState extends State<_MapPointPickerScreen> {
  YandexMapController? _controller;

  Future<void> _moveToUser() async {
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
      await _controller?.moveCamera(
        CameraUpdate.newCameraPosition(
          CameraPosition(
            target: Point(latitude: pos.latitude, longitude: pos.longitude),
            zoom: 15.0,
          ),
        ),
        animation: const MapAnimation(
          type: MapAnimationType.smooth,
          duration: 0.45,
        ),
      );
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final p = WinterPalette.of(context);

    return Scaffold(
      backgroundColor: p.scaffoldBg,
      appBar: AppBar(
        backgroundColor: p.scaffoldBg,
        foregroundColor: p.textPrimary,
        title: const Text('Выберите точку катка'),
      ),
      body: Stack(
        children: [
          YandexMap(
            nightModeEnabled: p.isDark,
            logoAlignment: const MapAlignment(
              horizontal: HorizontalAlignment.left,
              vertical: VerticalAlignment.top,
            ),
            onMapCreated: (ctrl) async {
              _controller = ctrl;
              await ctrl.moveCamera(
                CameraUpdate.newCameraPosition(
                  CameraPosition(target: widget.initialPoint, zoom: 14.5),
                ),
              );
            },
          ),
          const IgnorePointer(
            child: Center(
              child: Padding(
                padding: EdgeInsets.only(bottom: 34),
                child: Icon(
                  Icons.location_pin,
                  size: 46,
                  color: WinterColors.warmGold,
                ),
              ),
            ),
          ),
      
          Positioned(
            right: 12,
            top: MediaQuery.of(context).size.height * 0.25,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FrostedGlassBox(
                  borderRadius: 20,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 44,
                        height: 44,
                        child: IconButton(
                          padding: EdgeInsets.zero,
                          onPressed: () => _controller?.moveCamera(
                            CameraUpdate.zoomIn(),
                            animation: const MapAnimation(
                              type: MapAnimationType.smooth,
                              duration: 0.25,
                            ),
                          ),
                          icon: Icon(Icons.add_rounded,
                              color: p.textPrimary, size: 21),
                        ),
                      ),
                      Container(width: 24, height: 1, color: p.divider),
                      SizedBox(
                        width: 44,
                        height: 44,
                        child: IconButton(
                          padding: EdgeInsets.zero,
                          onPressed: () => _controller?.moveCamera(
                            CameraUpdate.zoomOut(),
                            animation: const MapAnimation(
                              type: MapAnimationType.smooth,
                              duration: 0.25,
                            ),
                          ),
                          icon: Icon(Icons.remove_rounded,
                              color: p.textPrimary, size: 21),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                FrostedGlassBox(
                  borderRadius: 20,
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: IconButton(
                      padding: EdgeInsets.zero,
                      onPressed: _moveToUser,
                      icon: Icon(Icons.my_location_rounded,
                          color: p.accent, size: 21),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 24,
            child: SizedBox(
              height: 52,
              child: ElevatedButton.icon(
                onPressed: () async {
                  final pos = await _controller?.getCameraPosition();
                  if (!context.mounted) return;
                  Navigator.of(context).pop(pos?.target ?? widget.initialPoint);
                },
                icon: const Icon(Icons.check_rounded),
                label: const Text('ПОДТВЕРДИТЬ ТОЧКУ'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: p.isDark
                      ? WinterColors.warmGold
                      : WinterColors.inkDark,
                  foregroundColor:
                      p.isDark ? WinterColors.inkDark : Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}