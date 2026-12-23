import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:image_picker/image_picker.dart';

import '../config/api_config.dart';
import '../models/rink_models.dart';

class ApiService {
  final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 12),
      receiveTimeout: const Duration(seconds: 20),
    ),
  );

  String? _adminToken;

  bool get isAdminAuthorized =>
      _adminToken != null && _adminToken!.isNotEmpty;

  void logoutAdmin() {
    _adminToken = null;
  }

  Options get _adminAuthOptions {
    if (!isAdminAuthorized) {
      throw Exception('Требуется авторизация модератора');
    }
    return Options(
      headers: {'Authorization': 'Bearer $_adminToken'},
    );
  }

  static DioMediaType? detectAllowedImageMime(String path) {
    final lower = path.toLowerCase();
    if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) {
      return DioMediaType('image', 'jpeg');
    }
    if (lower.endsWith('.png')) {
      return DioMediaType('image', 'png');
    }
    if (lower.endsWith('.webp')) {
      return DioMediaType('image', 'webp');
    }
    return null;
  }

  // ==================== ПУБЛИЧНЫЕ МЕТОДЫ ====================

  Future<List<RinkSummary>> getApprovedRinks({
    String? search,
    String? iceType,
    bool freeOnly = false,
  }) async {
    _dio.options.baseUrl = ApiConfig.baseUrl;

    final queryParams = <String, dynamic>{};
    if (search != null && search.trim().isNotEmpty) {
      queryParams['search'] = search.trim();
    }
    if (iceType != null && iceType.isNotEmpty) {
      queryParams['ice_type'] = iceType;
    }
    if (freeOnly) {
      queryParams['free_only'] = true;
    }

    final response = await _dio.get('/api/rinks', queryParameters: queryParams);
    final list = response.data as List<dynamic>;
    return list
        .map((e) => RinkSummary.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<RinkDetail> getRinkDetail(int rinkId) async {
    _dio.options.baseUrl = ApiConfig.baseUrl;
    final response = await _dio.get('/api/rinks/$rinkId');
    return RinkDetail.fromJson(response.data as Map<String, dynamic>);
  }

 
  Future<void> submitRink({
    required String name,
    required String address,
    required double lat,
    required double lon,
    required String iceType,
    required String description,
    required List<RinkTariff> tariffs,
    required List<XFile> photos,
  }) async {
    if (photos.isEmpty) {
      throw Exception('Прикрепите хотя бы 1 фотографию катка');
    }

    _dio.options.baseUrl = ApiConfig.baseUrl;

    final multipartPhotos = <MultipartFile>[];
    for (final file in photos) {
      final mime = detectAllowedImageMime(file.name) ??
          detectAllowedImageMime(file.path);
      if (mime == null) {
        throw Exception(
          'Неподдерживаемый формат фото "${file.name}". Разрешены JPEG, PNG и WebP.',
        );
      }
      multipartPhotos.add(
        await MultipartFile.fromFile(
          file.path,
          filename: file.name,
          contentType: mime,
        ),
      );
    }

    final tariffsPayload = tariffs
        .map((t) => {'title': t.title, 'price': t.price, 'unit': t.unit})
        .toList();

    final formData = FormData.fromMap({
      'name': name.trim(),
      'address': address.trim(),
      'lat': lat,
      'lon': lon,
      'ice_type': iceType,
      if (description.trim().isNotEmpty) 'description': description.trim(),
      'tariffs': jsonEncode(tariffsPayload),
      'photos': multipartPhotos,
    });

    await _dio.post(
      '/api/rinks/suggest',
      data: formData,
      options: Options(contentType: 'multipart/form-data'),
    );
  }

  // ==================== АДМИНИСТРАТИВНЫЕ МЕТОДЫ (Bearer) ====================

  Future<void> adminLogin(String password) async {
    _dio.options.baseUrl = ApiConfig.baseUrl;

    final response = await _dio.post(
      '/api/admin/login',
      data: {'password': password},
    );

    final data = response.data as Map<String, dynamic>;
    final token = (data['access_token'] ?? data['token']) as String?;
    if (token == null || token.isEmpty) {
      throw Exception('Сервер не вернул токен авторизации');
    }
    _adminToken = token;
  }

  Future<List<RinkDetail>> getPendingRinks() async {
    _dio.options.baseUrl = ApiConfig.baseUrl;

    final response = await _dio.get(
      '/api/admin/rinks',
      queryParameters: {'status': 'pending'},
      options: _adminAuthOptions,
    );
    final list = response.data as List<dynamic>;
    return list
        .map((e) => RinkDetail.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> approveRink(int rinkId) async {
    _dio.options.baseUrl = ApiConfig.baseUrl;
    await _dio.put(
      '/api/admin/rinks/$rinkId',
      data: {'status': 'approved'},
      options: _adminAuthOptions,
    );
  }

  Future<void> rejectRink(int rinkId) async {
    _dio.options.baseUrl = ApiConfig.baseUrl;
    await _dio.put(
      '/api/admin/rinks/$rinkId',
      data: {'status': 'rejected'},
      options: _adminAuthOptions,
    );
  }

  Future<void> deleteRink(int rinkId) async {
    _dio.options.baseUrl = ApiConfig.baseUrl;
    await _dio.delete(
      '/api/admin/rinks/$rinkId',
      options: _adminAuthOptions,
    );
  }
}