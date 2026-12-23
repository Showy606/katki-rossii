import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/api_config.dart';
import '../models/rink_models.dart';
import '../theme/winter_theme.dart';
import 'winter_widgets.dart';

class RinkBottomSheet extends StatefulWidget {
  final RinkDetail rink;
  final double? distanceKm;
  final bool isFavorite;
  final VoidCallback onToggleFavorite;

  const RinkBottomSheet({
    super.key,
    required this.rink,
    this.distanceKm,
    required this.isFavorite,
    required this.onToggleFavorite,
  });

  @override
  State<RinkBottomSheet> createState() => _RinkBottomSheetState();
}

class _RinkBottomSheetState extends State<RinkBottomSheet> {
  int _currentPhoto = 0;
  late bool _favorite;

  @override
  void initState() {
    super.initState();
    _favorite = widget.isFavorite;
  }

  Future<void> _openRoute() async {
    final lat = widget.rink.lat;
    final lon = widget.rink.lon;

    final naviUri =
        Uri.parse('yandexnavi://build_route_on_map?lat_to=$lat&lon_to=$lon');
    final webUri = Uri.parse('https://yandex.ru/maps/?rtext=~$lat,$lon');

    if (await canLaunchUrl(naviUri)) {
      await launchUrl(naviUri, mode: LaunchMode.externalApplication);
    } else {
      await launchUrl(webUri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rink = widget.rink;
    final p = WinterPalette.of(context);

    return DraggableScrollableSheet(
      initialChildSize: 0.68,
      minChildSize: 0.40,
      maxChildSize: 0.93,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: p.cardBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
            border: Border(top: BorderSide(color: p.border, width: 1)),
          ),
          child: ListView(
            controller: scrollController,
            padding: EdgeInsets.zero,
            children: [
              Stack(
                children: [
                  if (rink.photos.isNotEmpty)
                    SizedBox(
                      height: 230,
                      width: double.infinity,
                      child: ClipRRect(
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(30),
                          bottom: Radius.circular(28),
                        ),
                        child: PageView.builder(
                          itemCount: rink.photos.length,
                          onPageChanged: (idx) =>
                              setState(() => _currentPhoto = idx),
                          itemBuilder: (_, idx) {
                            final photoUrl =
                                ApiConfig.resolveMediaUrl(rink.photos[idx].url);
                            return Image.network(
                              photoUrl,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) =>
                                  const WinterFrostBackdrop(
                                height: 230,
                                borderRadius: BorderRadius.vertical(
                                  top: Radius.circular(30),
                                  bottom: Radius.circular(28),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    )
                  else
                    WinterFrostBackdrop(
                    height: 165,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(30),
                      bottom: Radius.circular(28),
                    ),
                    child: Align(
                      alignment: Alignment.bottomLeft,
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                          decoration: BoxDecoration(
                            color: p.cardBg.withValues(alpha: 0.88),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: p.border),
                          ),
                          child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'КАТКИ ДЛЯ ВАС',
                              style: TextStyle(
                                color: p.isDark
                                    ? WinterColors.warmGold
                                    : WinterColors.iceBlueDark,
                                fontSize: 10,
                                letterSpacing: 2.6,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              iceTypeLabel(rink.iceType),
                              style: TextStyle(
                                color: p.textPrimary,
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            ],
                          ),  
                        ),
                      ),
                    ),
                  ),

               
                  Positioned(
                    top: 10,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: Container(
                        width: 44,
                        height: 4,
                        decoration: BoxDecoration(
                          color: (p.isDark ? Colors.white : WinterColors.inkDark)
                              .withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  ),

                  Positioned(
                    top: 14,
                    right: 16,
                    child: GestureDetector(
                      onTap: () {
                        setState(() => _favorite = !_favorite);
                        widget.onToggleFavorite();
                      },
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: p.glassTint,
                          shape: BoxShape.circle,
                          border: Border.all(color: p.border),
                        ),
                        child: Icon(
                          _favorite ? Icons.favorite : Icons.favorite_border,
                          color: _favorite
                              ? const Color(0xFFFF6B6B)
                              : p.textPrimary,
                          size: 20,
                        ),
                      ),
                    ),
                  ),

                  if (rink.photos.length > 1)
                    Positioned(
                      bottom: 12,
                      left: 0,
                      right: 0,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(
                          rink.photos.length,
                          (idx) => AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            width: _currentPhoto == idx ? 18 : 7,
                            height: 7,
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(4),
                              color: _currentPhoto == idx
                                  ? WinterColors.warmGold
                                  : Colors.white.withValues(alpha: 0.5),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),

              Padding(
                padding: const EdgeInsets.fromLTRB(22, 20, 22, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      iceTypeShortLabel(rink.iceType).toUpperCase(),
                      style: TextStyle(
                        color: p.textSecondary,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 3.0,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      rink.name,
                      style: TextStyle(
                        color: p.textPrimary,
                        fontSize: 23,
                        fontWeight: FontWeight.w800,
                        height: 1.18,
                      ),
                    ),
                    Container(
                      width: 52,
                      height: 1.5,
                      margin: const EdgeInsets.symmetric(vertical: 12),
                      color: p.accent.withValues(alpha: 0.6),
                    ),

                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Icon(
                            Icons.location_on_outlined,
                            size: 18,
                            color: p.textSecondary,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            rink.address,
                            style: TextStyle(
                              color: p.textSecondary,
                              fontSize: 14,
                              height: 1.35,
                            ),
                          ),
                        ),
                        if (widget.distanceKm != null)
                          Container(
                            margin: const EdgeInsets.only(left: 8),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: p.elevatedBg,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: p.border),
                            ),
                            child: Text(
                              '${widget.distanceKm!.toStringAsFixed(1)} км',
                              style: TextStyle(
                                color: p.textPrimary,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),

                    if (rink.description != null &&
                        rink.description!.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      Text(
                        'О КАТКЕ',
                        style: TextStyle(
                          color: p.textSecondary,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 2.4,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        rink.description!,
                        style: TextStyle(
                          color: p.textPrimary,
                          fontSize: 15,
                          height: 1.45,
                        ),
                      ),
                    ],

                    const SizedBox(height: 20),
                    Text(
                      'ТАРИФЫ И ВХОД',
                      style: TextStyle(
                        color: p.textSecondary,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 2.4,
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (rink.tariffs.isEmpty)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: p.elevatedBg,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: p.border),
                        ),
                        child: Text(
                          'Тарифы уточняются на месте',
                          style: TextStyle(color: p.textSecondary),
                        ),
                      )
                    else
                      Container(
                        decoration: BoxDecoration(
                          color: p.elevatedBg,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: p.border),
                        ),
                        child: Column(
                          children: [
                            for (int i = 0; i < rink.tariffs.length; i++) ...[
                              if (i > 0)
                                Divider(
                                  height: 1,
                                  indent: 16,
                                  endIndent: 16,
                                  color: p.divider,
                                ),
                              ListTile(
                                dense: true,
                                title: Text(
                                  rink.tariffs[i].title,
                                  style: TextStyle(
                                    color: p.textPrimary,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                trailing: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: rink.tariffs[i].price == 0
                                        ? (p.isDark
                                            ? WinterColors.warmGold
                                                .withValues(alpha: 0.16)
                                            : WinterColors.warmGoldSoft)
                                        : (p.isDark
                                            ? WinterColors.iceBlue
                                                .withValues(alpha: 0.18)
                                            : WinterColors.iceBlueSoft),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    rink.tariffs[i].price == 0
                                        ? 'Бесплатно'
                                        : '${rink.tariffs[i].price} ₽ / ${rink.tariffs[i].unit}',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                      color: rink.tariffs[i].price == 0
                                          ? (p.isDark
                                              ? WinterColors.warmGold
                                              : WinterColors.warmGoldDark)
                                          : (p.isDark
                                              ? const Color(0xFFBBD9F7)
                                              : WinterColors.iceBlueDark),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),

                    const SizedBox(height: 22),

                    SizedBox(
                      width: double.infinity,
                      height: 54,
                      child: ElevatedButton.icon(
                        onPressed: _openRoute,
                        icon: const Icon(Icons.navigation_rounded, size: 20),
                        label: const Text(
                          'ПОСТРОИТЬ МАРШРУТ',
                          style: TextStyle(
                            letterSpacing: 1.6,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: p.isDark
                              ? WinterColors.warmGold
                              : WinterColors.inkDark,
                          foregroundColor:
                              p.isDark ? WinterColors.inkDark : Colors.white,
                          elevation: 3,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}