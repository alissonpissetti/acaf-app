import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Ícones de marca para links sociais (sem moldura de botão).
class GymSocialBrandIcon extends StatelessWidget {
  const GymSocialBrandIcon({super.key, required this.kind, this.size = 48});

  final String kind;
  final double size;

  static const _instagramGradient = LinearGradient(
    begin: Alignment.bottomLeft,
    end: Alignment.topRight,
    colors: [
      Color(0xFFFEDA75),
      Color(0xFFFA7E1E),
      Color(0xFFD62976),
      Color(0xFF962FBF),
      Color(0xFF4F5BD5),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(size * 0.28);
    final iconSize = size * 0.5;

    switch (kind) {
      case 'website':
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            borderRadius: radius,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                AppColors.movlyPeriwinkle,
                AppColors.movlyPurple,
              ],
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.movlyPurple.withValues(alpha: 0.22),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Icon(Icons.language_rounded, color: Colors.white, size: iconSize),
        );
      case 'instagram':
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            borderRadius: radius,
            gradient: _instagramGradient,
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFD62976).withValues(alpha: 0.35),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Center(
            child: _InstagramLogoGlyph(size: iconSize * 1.15),
          ),
        );
      case 'facebook':
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: const Color(0xFF1877F2),
            borderRadius: radius,
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF1877F2).withValues(alpha: 0.35),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Icon(Icons.facebook, color: Colors.white, size: iconSize * 1.05),
        );
      case 'whatsapp':
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: const Color(0xFF25D366),
            borderRadius: radius,
          ),
          child: Icon(Icons.chat_rounded, color: Colors.white, size: iconSize * 0.9),
        );
      case 'tiktok':
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: const Color(0xFF010101),
            borderRadius: radius,
          ),
          child: Icon(Icons.music_note_rounded, color: Colors.white, size: iconSize * 0.95),
        );
      case 'youtube':
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: const Color(0xFFFF0000),
            borderRadius: radius,
          ),
          child: Icon(Icons.play_arrow_rounded, color: Colors.white, size: iconSize * 1.1),
        );
      case 'linkedin':
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: const Color(0xFF0A66C2),
            borderRadius: radius,
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0A66C2).withValues(alpha: 0.35),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Center(
            child: _LinkedInLogoGlyph(size: iconSize * 1.18),
          ),
        );
      default:
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: AppColors.surfaceMuted,
            borderRadius: radius,
          ),
          child: Icon(Icons.link_rounded, color: AppColors.primary, size: iconSize),
        );
    }
  }
}

/// Contorno branco do logo Instagram (quadrado arredondo, lente e flash).
class _InstagramLogoGlyph extends StatelessWidget {
  const _InstagramLogoGlyph({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(size, size),
      painter: const _InstagramLogoPainter(),
    );
  }
}

class _InstagramLogoPainter extends CustomPainter {
  const _InstagramLogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final stroke = w * 0.07;
    final outline = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final inset = w * 0.12;
    final body = RRect.fromRectAndRadius(
      Rect.fromLTWH(inset, inset, w - inset * 2, w - inset * 2),
      Radius.circular(w * 0.26),
    );
    canvas.drawRRect(body, outline);

    final center = Offset(w * 0.5, w * 0.5);
    canvas.drawCircle(center, w * 0.17, outline);

    final dot = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(w * 0.74, w * 0.26), w * 0.05, dot);
  }

  @override
  bool shouldRepaint(covariant _InstagramLogoPainter oldDelegate) => false;
}

/// Glifo branco «in» do LinkedIn (conteúdo do logo, sem moldura — o tile já é azul).
class _LinkedInLogoGlyph extends StatelessWidget {
  const _LinkedInLogoGlyph({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(size, size),
      painter: const _LinkedInLogoPainter(),
    );
  }
}

class _LinkedInLogoPainter extends CustomPainter {
  const _LinkedInLogoPainter();

  static Path _glyphPath24() {
    final n = Path()
      ..moveTo(20.447, 20.452)
      ..lineTo(16.893, 20.452)
      ..lineTo(16.893, 14.883)
      ..cubicTo(16.893, 13.555, 16.866, 11.846, 15.041, 11.846)
      ..cubicTo(13.188, 11.846, 13.055, 13.291, 13.055, 14.785)
      ..lineTo(13.055, 20.452)
      ..lineTo(9.351, 20.452)
      ..lineTo(9.351, 9)
      ..lineTo(12.765, 9)
      ..lineTo(12.765, 10.561)
      ..lineTo(12.811, 10.561)
      ..cubicTo(13.288, 9.661, 14.448, 8.711, 16.181, 8.711)
      ..cubicTo(19.782, 8.711, 20.447, 11.081, 20.447, 14.166)
      ..lineTo(20.447, 20.452)
      ..close();

    final iDot = Path()
      ..addOval(Rect.fromCircle(center: const Offset(5.337, 7.433), radius: 2.065));
    final iBar = Path()..addRect(const Rect.fromLTWH(3.555, 9, 3.564, 11.452));

    return Path.combine(
      PathOperation.union,
      Path.combine(PathOperation.union, n, iDot),
      iBar,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 24;
    canvas.save();
    canvas.scale(scale);
    canvas.drawPath(
      _glyphPath24(),
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.fill,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _LinkedInLogoPainter oldDelegate) => false;
}