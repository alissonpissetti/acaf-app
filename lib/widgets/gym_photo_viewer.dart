import 'package:flutter/material.dart';

/// Abre fotos da academia em tela cheia com zoom (pinça) e arraste.
Future<void> openGymPhotoViewer(
  BuildContext context, {
  required List<String> sources,
  int initialIndex = 0,
}) {
  if (sources.isEmpty) return Future.value();
  final index = initialIndex.clamp(0, sources.length - 1);
  return Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (ctx) => GymPhotoViewerPage(sources: sources, initialIndex: index),
    ),
  );
}

class GymPhotoViewerPage extends StatefulWidget {
  const GymPhotoViewerPage({
    super.key,
    required this.sources,
    required this.initialIndex,
  });

  final List<String> sources;
  final int initialIndex;

  @override
  State<GymPhotoViewerPage> createState() => _GymPhotoViewerPageState();
}

class _GymPhotoViewerPageState extends State<GymPhotoViewerPage> {
  late final PageController _pageController;
  late int _index;

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.sources.length;
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            PageView.builder(
              controller: _pageController,
              itemCount: count,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (context, index) {
                return _ZoomablePhotoPage(source: widget.sources[index]);
              },
            ),
            Positioned(
              top: 8,
              left: 4,
              right: 4,
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                    tooltip: 'Fechar',
                  ),
                  const Spacer(),
                  if (count > 1)
                    Text(
                      '${_index + 1} / $count',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ZoomablePhotoPage extends StatelessWidget {
  const _ZoomablePhotoPage({required this.source});

  final String source;

  bool get _isNetwork =>
      source.startsWith('http://') || source.startsWith('https://');

  @override
  Widget build(BuildContext context) {
    final Widget image = _isNetwork
        ? Image.network(
            source,
            fit: BoxFit.contain,
            loadingBuilder: (context, child, progress) {
              if (progress == null) return child;
              return Center(
                child: CircularProgressIndicator(
                  value: progress.expectedTotalBytes != null
                      ? progress.cumulativeBytesLoaded / progress.expectedTotalBytes!
                      : null,
                  color: Colors.white70,
                ),
              );
            },
            errorBuilder: (context, error, stackTrace) => const _PhotoError(),
          )
        : Image.asset(
            source,
            fit: BoxFit.contain,
            errorBuilder: (context, error, stackTrace) => const _PhotoError(),
          );

    return Center(
      child: InteractiveViewer(
        minScale: 1,
        maxScale: 4,
        panEnabled: true,
        scaleEnabled: true,
        boundaryMargin: const EdgeInsets.all(24),
        child: image,
      ),
    );
  }
}

class _PhotoError extends StatelessWidget {
  const _PhotoError();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.broken_image_outlined, size: 48, color: Colors.white.withValues(alpha: 0.6)),
          const SizedBox(height: 8),
          Text(
            'Não foi possível carregar esta foto.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 14),
          ),
        ],
      ),
    );
  }
}