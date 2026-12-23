import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import '../models/rink_models.dart';
import '../theme/winter_theme.dart';


class FrostedGlassBox extends StatelessWidget {
  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry? padding;
  final Color? tintColor;
  final double blurSigma;
  final Border? border;

  const FrostedGlassBox({
    super.key,
    required this.child,
    this.borderRadius = 22,
    this.padding,
    this.tintColor,
    this.blurSigma = 16,
    this.border,
  });

  @override
  Widget build(BuildContext context) {
    final p = WinterPalette.of(context);

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: tintColor ?? p.glassTint,
            borderRadius: BorderRadius.circular(borderRadius),
            border: border ?? Border.all(color: p.border, width: 1),
            boxShadow: [
              BoxShadow(
                color: p.shadowColor,
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }
}


class WinterRinkIllustration extends StatelessWidget {
  final double height;
  final Widget? child;
  final BorderRadius borderRadius;

  const WinterRinkIllustration({
    super.key,
    required this.height,
    this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(24)),
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ClipRRect(
      borderRadius: borderRadius,
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            CustomPaint(painter: _IceRinkScenePainter(isDark: isDark)),
            if (child != null) child!,
          ],
        ),
      ),
    );
  }
}


class WinterFrostBackdrop extends StatelessWidget {
  final double height;
  final Widget? child;
  final BorderRadius borderRadius;

  const WinterFrostBackdrop({
    super.key,
    required this.height,
    this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(24)),
  });

  @override
  Widget build(BuildContext context) {
    return WinterRinkIllustration(
      height: height,
      borderRadius: borderRadius,
      child: child,
    );
  }
}

class _IceRinkScenePainter extends CustomPainter {
  final bool isDark;

  const _IceRinkScenePainter({required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;


    final skyPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: isDark
            ? const [Color(0xFF0E182A), Color(0xFF1A2A42), Color(0xFF233754)]
            : const [Color(0xFFC5DCF2), Color(0xFFDCEBF8), Color(0xFFEEF5FC)],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), skyPaint);


    final hillPath = Path()
      ..moveTo(0, h * 0.58)
      ..quadraticBezierTo(w * 0.25, h * 0.48, w * 0.52, h * 0.56)
      ..quadraticBezierTo(w * 0.80, h * 0.63, w, h * 0.50)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      hillPath,
      Paint()
        ..color = isDark ? const Color(0xFF142134) : const Color(0xFFD0E2F2),
    );


    final treeColor =
        isDark ? const Color(0xFF0D1726) : const Color(0xFF6B8FB4);
    final snowCapColor =
        isDark ? Colors.white.withValues(alpha: 0.22) : Colors.white70;
    _drawPineTree(canvas, Offset(w * 0.11, h * 0.58), 36, treeColor, snowCapColor);
    _drawPineTree(canvas, Offset(w * 0.19, h * 0.56), 25, treeColor, snowCapColor);
    _drawPineTree(canvas, Offset(w * 0.84, h * 0.56), 30, treeColor, snowCapColor);
    _drawPineTree(canvas, Offset(w * 0.92, h * 0.59), 40, treeColor, snowCapColor);


    final polePaint = Paint()
      ..color = (isDark ? Colors.white : WinterColors.inkDark)
          .withValues(alpha: 0.26)
      ..strokeWidth = 2.0;
    final leftPoleTop = Offset(w * 0.14, h * 0.20);
    final rightPoleTop = Offset(w * 0.86, h * 0.20);
    canvas.drawLine(leftPoleTop, Offset(w * 0.14, h * 0.62), polePaint);
    canvas.drawLine(rightPoleTop, Offset(w * 0.86, h * 0.62), polePaint);

    final wireControl = Offset(w * 0.50, h * 0.36);
    final wirePath = Path()
      ..moveTo(leftPoleTop.dx, leftPoleTop.dy)
      ..quadraticBezierTo(
        wireControl.dx,
        wireControl.dy,
        rightPoleTop.dx,
        rightPoleTop.dy,
      );
    canvas.drawPath(
      wirePath,
      Paint()
        ..color = (isDark ? Colors.white : WinterColors.inkDark)
            .withValues(alpha: 0.22)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );


    const bulbCount = 9;
    for (int i = 1; i < bulbCount; i++) {
      final t = i / bulbCount;
      final inv = 1 - t;
      final bx = inv * inv * leftPoleTop.dx +
          2 * inv * t * wireControl.dx +
          t * t * rightPoleTop.dx;
      final by = inv * inv * leftPoleTop.dy +
          2 * inv * t * wireControl.dy +
          t * t * rightPoleTop.dy;
      final bulbPos = Offset(bx, by + 2.5);

      canvas.drawCircle(
        bulbPos,
        10,
        Paint()
          ..color = WinterColors.warmGold.withValues(alpha: isDark ? 0.28 : 0.35)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
      );
      canvas.drawCircle(
        bulbPos,
        2.6,
        Paint()..color = const Color(0xFFFFE5A8),
      );
    }


    final rinkRect = Rect.fromCenter(
      center: Offset(w * 0.50, h * 0.82),
      width: w * 0.90,
      height: h * 0.60,
    );

    canvas.drawOval(
      rinkRect.inflate(5),
      Paint()
        ..color = isDark
            ? const Color(0xFF2B3F5C)
            : const Color(0xFF9CB8D4),
    );


    final icePaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: isDark
            ? const [Color(0xFF4B76A8), Color(0xFF7CAAD8), Color(0xFF395D88)]
            : const [Color(0xFFEAF4FD), Color(0xFFFFFFFF), Color(0xFFD2E6F8)],
      ).createShader(rinkRect);
    canvas.drawOval(rinkRect, icePaint);


    canvas.drawOval(
      rinkRect,
      Paint()
        ..color = Colors.white.withValues(alpha: isDark ? 0.55 : 0.9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );


    canvas.save();
    canvas.clipPath(Path()..addOval(rinkRect));


    final glossPath = Path()
      ..moveTo(w * 0.18, h * 0.55)
      ..lineTo(w * 0.36, h * 0.55)
      ..lineTo(w * 0.22, h)
      ..lineTo(w * 0.04, h)
      ..close();
    canvas.drawPath(
      glossPath,
      Paint()..color = Colors.white.withValues(alpha: isDark ? 0.14 : 0.45),
    );


    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.50, h * 0.72),
        width: w * 0.45,
        height: h * 0.18,
      ),
      Paint()
        ..color = WinterColors.warmGold.withValues(alpha: isDark ? 0.14 : 0.16)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
    );


    final skatePaint = Paint()
      ..color = Colors.white.withValues(alpha: isDark ? 0.45 : 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;

    final arc1 = Path()
      ..moveTo(w * 0.24, h * 0.78)
      ..quadraticBezierTo(w * 0.45, h * 0.65, w * 0.64, h * 0.79);
    final arc2 = Path()
      ..moveTo(w * 0.35, h * 0.90)
      ..quadraticBezierTo(w * 0.56, h * 0.74, w * 0.78, h * 0.84);
    final arc3 = Path()
      ..moveTo(w * 0.42, h * 0.68)
      ..quadraticBezierTo(w * 0.52, h * 0.75, w * 0.47, h * 0.88);
    canvas.drawPath(arc1, skatePaint);
    canvas.drawPath(arc2, skatePaint);
    canvas.drawPath(arc3, skatePaint..strokeWidth = 1.0);

    canvas.restore();


    final rnd = math.Random(26);
    final snowDot = Paint()
      ..color = (isDark ? Colors.white : const Color(0xFF6B96C2))
          .withValues(alpha: isDark ? 0.45 : 0.35);
    for (int i = 0; i < 28; i++) {
      canvas.drawCircle(
        Offset(rnd.nextDouble() * w, rnd.nextDouble() * h * 0.55),
        0.9 + rnd.nextDouble() * 1.4,
        snowDot,
      );
    }
  }

  void _drawPineTree(
    Canvas canvas,
    Offset base,
    double height,
    Color color,
    Color snowColor,
  ) {
    final p = Paint()..color = color;
    final snowP = Paint()..color = snowColor;

    for (int tier = 0; tier < 3; tier++) {
      final tierTop = base.dy - height + tier * (height * 0.26);
      final tierBottom = tierTop + height * 0.44;
      final halfW = (height * 0.18) + tier * (height * 0.09);

      final path = Path()
        ..moveTo(base.dx, tierTop)
        ..lineTo(base.dx - halfW, tierBottom)
        ..lineTo(base.dx + halfW, tierBottom)
        ..close();
      canvas.drawPath(path, p);

      final cap = Path()
        ..moveTo(base.dx, tierTop)
        ..lineTo(base.dx - halfW * 0.45, tierTop + height * 0.14)
        ..lineTo(base.dx + halfW * 0.45, tierTop + height * 0.14)
        ..close();
      canvas.drawPath(cap, snowP);
    }
  }

  @override
  bool shouldRepaint(covariant _IceRinkScenePainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}


class WinterRinkListCard extends StatelessWidget {
  final RinkSummary rink;
  final double distanceKm;
  final bool isFavorite;
  final VoidCallback onTapCard;
  final VoidCallback onShowOnMap;
  final VoidCallback onToggleFavorite;

  const WinterRinkListCard({
    super.key,
    required this.rink,
    required this.distanceKm,
    required this.isFavorite,
    required this.onTapCard,
    required this.onShowOnMap,
    required this.onToggleFavorite,
  });

  @override
  Widget build(BuildContext context) {
    final p = WinterPalette.of(context);
    final priceLabel = rink.minPrice == null
        ? 'Уточняйте'
        : (rink.minPrice == 0 ? 'Бесплатно' : 'от ${rink.minPrice} ₽');

    final badgeBg = rink.isFree
        ? (p.isDark
            ? WinterColors.warmGold.withValues(alpha: 0.16)
            : WinterColors.warmGoldSoft)
        : (p.isDark
            ? WinterColors.iceBlue.withValues(alpha: 0.18)
            : WinterColors.iceBlueSoft);
    final badgeFg = rink.isFree
        ? (p.isDark ? WinterColors.warmGold : WinterColors.warmGoldDark)
        : (p.isDark ? const Color(0xFFBBD9F7) : WinterColors.iceBlueDark);
    final badgeBorder = rink.isFree
        ? WinterColors.warmGold.withValues(alpha: p.isDark ? 0.45 : 0.85)
        : WinterColors.iceBlue.withValues(alpha: 0.35);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTapCard,
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
          color: p.cardBg,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: p.border, width: 1.1),
          boxShadow: [
            BoxShadow(
              color: p.shadowColor,
              blurRadius: 16,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(right: 136, top: 4),
                        child: Text(
                          iceTypeShortLabel(rink.iceType).toUpperCase(),
                          style: TextStyle(
                            color: p.textSecondary,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 2.2,
                            height: 1.1,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        width: 38,
                        height: 1.5,
                        color: p.accent.withValues(alpha: 0.72),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        rink.name,
                        style: TextStyle(
                          color: p.textPrimary,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          height: 1.2,
                        ),
                      ),
                    ],
                  ),
                  Positioned(
                    top: 0,
                    right: 0,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: badgeBg,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: badgeBorder),
                          ),
                          child: Text(
                            priceLabel,
                            style: TextStyle(
                              color: badgeFg,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: onToggleFavorite,
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: Icon(
                              isFavorite
                                  ? Icons.favorite
                                  : Icons.favorite_border,
                              color: isFavorite
                                  ? const Color(0xFFE05A5A)
                                  : p.textSecondary,
                              size: 22,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Icon(
                    Icons.location_on_outlined,
                    size: 15,
                    color: p.textSecondary,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      rink.address,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: p.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: p.elevatedBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.near_me_outlined,
                          size: 13,
                          color: p.textPrimary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${distanceKm.toStringAsFixed(1)} км',
                          style: TextStyle(
                            color: p.textPrimary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: onShowOnMap,
                    style: TextButton.styleFrom(
                      foregroundColor: p.textPrimary,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      backgroundColor: p.elevatedBg,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: p.border),
                      ),
                    ),
                    icon: const Icon(Icons.map_outlined, size: 16),
                    label: const Text(
                      'На карте',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}