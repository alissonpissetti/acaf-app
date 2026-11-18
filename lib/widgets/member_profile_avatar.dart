import 'dart:io';

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

class MemberProfileAvatar extends StatefulWidget {
  const MemberProfileAvatar({
    super.key,
    required this.displayName,
    this.imagePath,
    this.imageUrl,
    this.imageRevision = 0,
    this.radius = 20,
    this.onTap,
    this.showEditHint = false,
  });

  final String displayName;
  final String? imagePath;
  /// URL pública no storage (fallback quando ainda não há cache local).
  final String? imageUrl;
  final int imageRevision;
  final double radius;
  final VoidCallback? onTap;
  final bool showEditHint;

  @override
  State<MemberProfileAvatar> createState() => _MemberProfileAvatarState();
}

class _MemberProfileAvatarState extends State<MemberProfileAvatar> {
  ImageProvider? _imageProvider;

  @override
  void initState() {
    super.initState();
    _syncImageProvider();
  }

  @override
  void didUpdateWidget(MemberProfileAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imagePath != widget.imagePath ||
        oldWidget.imageUrl != widget.imageUrl ||
        oldWidget.imageRevision != widget.imageRevision) {
      _syncImageProvider();
    }
  }

  void _syncImageProvider() {
    final previous = _imageProvider;
    if (previous is FileImage) {
      previous.evict();
    } else if (previous is NetworkImage) {
      previous.evict();
    }

    final path = widget.imagePath?.trim();
    if (path != null && path.isNotEmpty) {
      _imageProvider = FileImage(File(path));
      return;
    }

    final url = widget.imageUrl?.trim();
    if (url != null && url.isNotEmpty) {
      _imageProvider = NetworkImage(url);
      return;
    }

    _imageProvider = null;
  }

  @override
  Widget build(BuildContext context) {
    final hasImage = _imageProvider != null;

    Widget avatar = CircleAvatar(
      radius: widget.radius,
      backgroundColor: AppColors.purpleSoft,
      backgroundImage: _imageProvider,
      child: hasImage
          ? null
          : Text(
              _initials(widget.displayName),
              style: AppTypography.label.copyWith(
                color: AppColors.primary,
                fontSize: widget.radius * 0.72,
              ),
            ),
    );

    if (widget.showEditHint && widget.onTap != null) {
      avatar = Stack(
        clipBehavior: Clip.none,
        children: [
          avatar,
          Positioned(
            right: -2,
            bottom: -2,
            child: Material(
              color: AppColors.primary,
              shape: const CircleBorder(),
              elevation: 1,
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Icon(Icons.photo_camera_rounded, size: widget.radius * 0.55, color: Colors.white),
              ),
            ),
          ),
        ],
      );
    }

    if (widget.onTap == null) return avatar;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: widget.onTap,
        child: avatar,
      ),
    );
  }

  static String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).take(2);
    return parts.map((p) => p[0].toUpperCase()).join();
  }
}