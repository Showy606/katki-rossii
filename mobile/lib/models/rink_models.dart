import 'dart:math' as math;

class RinkPhoto {
  final int id;
  final String url;
  final bool isMain;

  RinkPhoto({required this.id, required this.url, required this.isMain});

  factory RinkPhoto.fromJson(Map<String, dynamic> json) {
    return RinkPhoto(
      id: json['id'] as int,
      url: json['url'] as String,
      isMain: json['is_main'] as bool? ?? false,
    );
  }
}

class RinkTariff {
  final int? id;
  final String title;
  final int price;
  final String unit;

  RinkTariff({
    this.id,
    required this.title,
    required this.price,
    required this.unit,
  });

  factory RinkTariff.fromJson(Map<String, dynamic> json) {
    return RinkTariff(
      id: json['id'] as int?,
      title: json['title'] as String,
      price: json['price'] as int,
      unit: json['unit'] as String? ?? 'сеанс',
    );
  }
}

class RinkSummary {
  final int id;
  final String name;
  final String address;
  final double lat;
  final double lon;
  final String iceType;
  final String? mainPhotoUrl;
  final int? minPrice;

  RinkSummary({
    required this.id,
    required this.name,
    required this.address,
    required this.lat,
    required this.lon,
    required this.iceType,
    this.mainPhotoUrl,
    this.minPrice,
  });

  bool get isFree => minPrice == 0;

  double distanceKmTo(double fromLat, double fromLon) {
    const r = 6371.0;
    final dLat = _toRad(lat - fromLat);
    final dLon = _toRad(lon - fromLon);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_toRad(fromLat)) *
            math.cos(_toRad(lat)) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    return r * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }

  static double _toRad(double deg) => deg * math.pi / 180.0;

  factory RinkSummary.fromJson(Map<String, dynamic> json) {
    return RinkSummary(
      id: json['id'] as int,
      name: json['name'] as String,
      address: json['address'] as String,
      lat: (json['lat'] as num).toDouble(),
      lon: (json['lon'] as num).toDouble(),
      iceType: json['ice_type'] as String,
      mainPhotoUrl: json['main_photo_url'] as String?,
      minPrice: json['min_price'] as int?,
    );
  }
}

class RinkDetail {
  final int id;
  final String name;
  final String address;
  final double lat;
  final double lon;
  final String? description;
  final String iceType;
  final String status;
  final String updatedAt;
  final List<RinkPhoto> photos;
  final List<RinkTariff> tariffs;

  RinkDetail({
    required this.id,
    required this.name,
    required this.address,
    required this.lat,
    required this.lon,
    this.description,
    required this.iceType,
    required this.status,
    required this.updatedAt,
    required this.photos,
    required this.tariffs,
  });

  factory RinkDetail.fromJson(Map<String, dynamic> json) {
    return RinkDetail(
      id: json['id'] as int,
      name: json['name'] as String,
      address: json['address'] as String,
      lat: (json['lat'] as num).toDouble(),
      lon: (json['lon'] as num).toDouble(),
      description: json['description'] as String?,
      iceType: json['ice_type'] as String,
      status: json['status'] as String,
      updatedAt: json['updated_at'] as String? ?? '',
      photos: (json['photos'] as List<dynamic>? ?? [])
          .map((e) => RinkPhoto.fromJson(e as Map<String, dynamic>))
          .toList(),
      tariffs: (json['tariffs'] as List<dynamic>? ?? [])
          .map((e) => RinkTariff.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

String iceTypeLabel(String iceType) {
  switch (iceType) {
    case 'indoor':
      return 'Крытый каток';
    case 'outdoor_artificial':
      return 'Открытый · искусственный лёд';
    case 'outdoor_natural':
      return 'Открытый · натуральный лёд';
    default:
      return iceType;
  }
}

String iceTypeShortLabel(String iceType) {
  switch (iceType) {
    case 'indoor':
      return 'Крытый';
    case 'outdoor_artificial':
      return 'Иск. лёд';
    case 'outdoor_natural':
      return 'Нат. лёд';
    default:
      return iceType;
  }
}