import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../auth/auth_service.dart';
import '../theme/pinjamin_colors.dart';
import '../widgets/pinjamin_background.dart';

class ItemDetailScreen extends StatefulWidget {
  const ItemDetailScreen({
    super.key,
    required this.itemId,
    required this.authService,
    required this.onBack,
  });

  final String itemId;
  final AuthService authService;
  final VoidCallback onBack;

  @override
  State<ItemDetailScreen> createState() => _ItemDetailScreenState();
}

class _ItemDetailScreenState extends State<ItemDetailScreen> {
  late Future<CatalogItem> _itemFuture;

  @override
  void initState() {
    super.initState();
    _loadItem();
  }

  void _loadItem() {
    _itemFuture = widget.authService.loadItemDetail(widget.itemId);
  }

  void _retry() {
    setState(_loadItem);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PinjaminBackground(
        child: SafeArea(
          child: Column(
            children: [
              _buildHeader(context),
              Expanded(
                child: FutureBuilder<CatalogItem>(
                  future: _itemFuture,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const Center(
                        child: CircularProgressIndicator(
                          color: PinjaminColors.deepInk,
                          semanticsLabel: 'Memuat detail barang',
                        ),
                      );
                    }

                    if (snapshot.hasError || snapshot.data == null) {
                      return _buildError(context, snapshot.error);
                    }

                    return _buildDetails(context, snapshot.data!);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 20, 8),
      child: Row(
        children: [
          IconButton(
            key: const Key('itemDetail.back'),
            tooltip: 'Kembali ke katalog',
            onPressed: widget.onBack,
            icon: const Icon(Icons.arrow_back_rounded),
            color: PinjaminColors.deepInk,
          ),
          const SizedBox(width: 4),
          Text(
            'Detail barang',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: PinjaminColors.deepInk,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildError(BuildContext context, Object? error) {
    final message = error is AuthFailure
        ? error.message
        : 'Detail barang belum dapat dimuat. Coba lagi.';

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              size: 46,
              color: PinjaminColors.deepInk,
            ),
            const SizedBox(height: 13),
            Text(
              message,
              key: const Key('itemDetail.error'),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: 17),
            FilledButton.icon(
              key: const Key('itemDetail.retry'),
              onPressed: _retry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Coba lagi'),
              style: FilledButton.styleFrom(
                backgroundColor: PinjaminColors.deepInk,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetails(BuildContext context, CatalogItem item) {
    final reduceMotion = MediaQuery.of(context).disableAnimations;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: reduceMotion ? 1 : 0.98, end: 1),
      duration: reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      builder: (context, scale, child) => Opacity(
        opacity: reduceMotion ? 1 : ((scale - 0.98) / 0.02).clamp(0, 1),
        child: Transform.scale(scale: scale, child: child),
      ),
      child: SingleChildScrollView(
        key: const Key('itemDetail.content'),
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildGallery(item),
            const SizedBox(height: 18),
            Card(
              elevation: 3,
              color: Colors.white.withValues(alpha: 0.96),
              surfaceTintColor: Colors.transparent,
              shadowColor: PinjaminColors.deepInk.withValues(alpha: 0.13),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(23),
              ),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      key: const Key('itemDetail.title'),
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(
                            color: PinjaminColors.deepInk,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Rp ${item.dailyPrice} / hari',
                      key: const Key('itemDetail.price'),
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: PinjaminColors.deepInk,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 18),
                    _buildLabel(context, 'Deskripsi'),
                    const SizedBox(height: 5),
                    Text(
                      item.description,
                      key: const Key('itemDetail.description'),
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                    const SizedBox(height: 18),
                    _buildLabel(context, 'Kondisi'),
                    const SizedBox(height: 5),
                    Text(
                      item.itemCondition.replaceAll('_', ' '),
                      key: const Key('itemDetail.condition'),
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                    if (item.conditionNotes != null) ...[
                      const SizedBox(height: 16),
                      _buildLabel(context, 'Catatan kondisi'),
                      const SizedBox(height: 5),
                      Text(
                        item.conditionNotes!,
                        key: const Key('itemDetail.conditionNotes'),
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                    ],
                    const SizedBox(height: 18),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: PinjaminColors.warmSunsetPeach.withValues(
                          alpha: 0.34,
                        ),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        child: Text(
                          item.listingStatus.replaceAll('_', ' '),
                          key: const Key('itemDetail.listingStatus'),
                          style: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(
                                color: PinjaminColors.deepInk,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGallery(CatalogItem item) {
    if (item.images.isEmpty) {
      return const SizedBox(
        height: 220,
        child: _DetailImagePlaceholder(label: 'Tidak ada foto barang.'),
      );
    }

    return SizedBox(
      height: 220,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: item.images.length,
        itemBuilder: (context, index) => SizedBox(
          width: 320,
          child: _DetailImage(
            key: ValueKey('itemDetail.image.${item.images[index].id}'),
            authService: widget.authService,
            image: item.images[index],
          ),
        ),
        separatorBuilder: (context, index) => const SizedBox(width: 12),
      ),
    );
  }

  Widget _buildLabel(BuildContext context, String label) {
    return Text(
      label,
      style: Theme.of(context).textTheme.labelLarge?.copyWith(
        color: PinjaminColors.deepInk,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

class _DetailImage extends StatefulWidget {
  const _DetailImage({
    super.key,
    required this.authService,
    required this.image,
  });

  final AuthService authService;
  final CatalogItemImage image;

  @override
  State<_DetailImage> createState() => _DetailImageState();
}

class _DetailImageState extends State<_DetailImage> {
  late Future<Uint8List> _imageBytes;

  @override
  void initState() {
    super.initState();
    _loadImage();
  }

  void _loadImage() {
    _imageBytes = widget.authService.loadItemImage(widget.image.url);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List>(
      future: _imageBytes,
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        if (bytes == null) {
          return const _DetailImagePlaceholder(label: null);
        }

        return ClipRRect(
          borderRadius: BorderRadius.circular(23),
          child: Image.memory(
            bytes,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) =>
                const _DetailImagePlaceholder(label: null),
          ),
        );
      },
    );
  }
}

class _DetailImagePlaceholder extends StatelessWidget {
  const _DetailImagePlaceholder({required this.label});

  final String? label;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: PinjaminColors.softLavenderWhite,
        borderRadius: BorderRadius.circular(23),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.image_outlined,
              size: 42,
              color: PinjaminColors.deepInk.withValues(alpha: 0.45),
            ),
            if (label != null) ...[const SizedBox(height: 8), Text(label!)],
          ],
        ),
      ),
    );
  }
}
