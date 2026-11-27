import 'package:flutter/material.dart';

import '../models/gym.dart';
import '../models/gym_network.dart';
import '../theme/app_colors.dart';
import 'gym_hero_visual.dart';
import 'gym_photo_viewer.dart';

/// Carrossel de fotos no detalhe da unidade.
class GymPhotoGallery extends StatefulWidget {
  const GymPhotoGallery({
    super.key,
    required this.gym,
    this.network,
    this.height = 200,
    this.logoHeight = 64,
  });

  final Gym gym;
  final GymNetwork? network;
  final double height;
  final double logoHeight;

  @override
  State<GymPhotoGallery> createState() => _GymPhotoGalleryState();
}

class _GymPhotoGalleryState extends State<GymPhotoGallery> {
  final _controller = PageController();
  int _index = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _sizedHero(Widget child, {VoidCallback? onTap}) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final h = constraints.maxHeight.isFinite && constraints.maxHeight > 0
            ? constraints.maxHeight
            : widget.height;
        Widget content = SizedBox(width: double.infinity, height: h, child: child);
        if (onTap != null) {
          content = Stack(
            fit: StackFit.expand,
            children: [
              content,
              Positioned.fill(
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: onTap,
                    child: Semantics(
                      button: true,
                      label: 'Ampliar foto da academia',
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
              ),
            ],
          );
        }
        return SizedBox(width: double.infinity, height: h, child: content);
      },
    );
  }

  void _openViewer(BuildContext context, List<String> photos) {
    openGymPhotoViewer(context, sources: photos, initialIndex: _index);
  }

  @override
  Widget build(BuildContext context) {
    final photos = widget.gym.photoAssets;
    final heroLogoAlignment = GymHeroLogoAlignment.bottomRight;

    if (photos.isEmpty) {
      return _sizedHero(
        GymHeroVisual(
          gym: widget.gym,
          network: widget.network,
          overlayLogoHeight: widget.logoHeight,
          logoAlignment: heroLogoAlignment,
          photoScrim: PhotoScrim.subtle,
        ),
      );
    }

    if (photos.length == 1) {
      return _sizedHero(
        GymHeroVisual(
          gym: widget.gym,
          network: widget.network,
          overlayLogoHeight: widget.logoHeight,
          heroImageOverride: photos.first,
          logoAlignment: heroLogoAlignment,
          photoScrim: PhotoScrim.subtle,
        ),
        onTap: () => _openViewer(context, photos),
      );
    }

    return _sizedHero(
      Stack(
        fit: StackFit.expand,
        children: [
          PageView.builder(
            controller: _controller,
            itemCount: photos.length,
            onPageChanged: (i) => setState(() => _index = i),
            itemBuilder: (context, index) {
              return GymHeroVisual(
                gym: widget.gym,
                network: widget.network,
                overlayLogoHeight: widget.logoHeight,
                heroImageOverride: photos[index],
                showBrandLogo: false,
                logoAlignment: heroLogoAlignment,
                photoScrim: PhotoScrim.subtle,
              );
            },
          ),
          GymHeroVisual.floatingLogo(
            gym: widget.gym,
            network: widget.network,
            overlayLogoHeight: widget.logoHeight,
            alignment: heroLogoAlignment,
          ),
          Positioned(
            bottom: 10,
            left: 0,
            right: 0,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                photos.length,
                (i) => Container(
                  width: i == _index ? 18 : 6,
                  height: 6,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: BoxDecoration(
                    color: i == _index ? AppColors.orange : Colors.white.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      onTap: () => _openViewer(context, photos),
    );
  }
}
