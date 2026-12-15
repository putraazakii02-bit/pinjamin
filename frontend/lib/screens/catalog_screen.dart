import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../auth/auth_service.dart';
import '../formatters/daily_price_formatter.dart';
import '../theme/pinjamin_colors.dart';
import '../widgets/pinjamin_background.dart';

class CatalogScreen extends StatefulWidget {
  const CatalogScreen({
    super.key,
    required this.authService,
    required this.onOpenProfile,
    required this.onOpenItem,
    this.onOpenMyItems,
    this.onOpenNotifications,
    this.onOpenRentalRequests,
    this.onOpenRentalTransactions,
    this.onOpenAdminCategories,
  });

  final AuthService authService;
  final VoidCallback onOpenProfile;
  final ValueChanged<String> onOpenItem;
  final VoidCallback? onOpenMyItems;
  final VoidCallback? onOpenNotifications;
  final VoidCallback? onOpenRentalRequests;
  final VoidCallback? onOpenRentalTransactions;
  final VoidCallback? onOpenAdminCategories;

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  final _searchController = TextEditingController();
  List<CatalogItem> _items = const [];
  String? _errorMessage;
  String? _activeSearch;
  bool _isLoading = true;
  int _requestGeneration = 0;

  @override
  void initState() {
    super.initState();
    _loadItems();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadItems({String? search}) async {
    final requestGeneration = ++_requestGeneration;
    final normalizedSearch = search?.trim();

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _activeSearch = normalizedSearch == null || normalizedSearch.isEmpty
          ? null
          : normalizedSearch;
    });

    try {
      final items = await widget.authService.loadItems(search: _activeSearch);
      if (!mounted || requestGeneration != _requestGeneration) return;
      setState(() {
        _items = items;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted || requestGeneration != _requestGeneration) return;
      setState(() {
        _errorMessage = error is AuthFailure
            ? error.message
            : 'Katalog belum dapat dimuat. Coba lagi.';
        _isLoading = false;
      });
    }
  }

  Future<void> _searchItems() => _loadItems(search: _searchController.text);

  Future<void> _clearSearch() {
    _searchController.clear();
    return _loadItems();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PinjaminBackground(
        child: SafeArea(
          child: CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                sliver: SliverToBoxAdapter(child: _buildHeader(context)),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(22, 16, 22, 10),
                sliver: SliverToBoxAdapter(child: _buildIntro(context)),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(22, 4, 22, 10),
                sliver: SliverToBoxAdapter(child: _buildSearch()),
              ),
              if (_isLoading)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: CircularProgressIndicator(
                      color: PinjaminColors.deepInk,
                      semanticsLabel: 'Memuat katalog barang',
                    ),
                  ),
                )
              else if (_errorMessage != null)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _buildError(context),
                )
              else if (_items.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _buildEmptyState(context),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 26),
                  sliver: SliverList.separated(
                    itemCount: _items.length,
                    itemBuilder: (context, index) => _CatalogItemCard(
                      item: _items[index],
                      authService: widget.authService,
                      index: index,
                      onTap: () => widget.onOpenItem(_items[index].id),
                    ),
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 15),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'PINJAM[in]',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: PinjaminColors.deepInk,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 2,
                ),
              ),
            ),
            TextButton.icon(
              key: const Key('catalog.profile'),
              onPressed: widget.onOpenProfile,
              icon: const Icon(Icons.person_outline_rounded, size: 19),
              label: const Text('Profil'),
              style: TextButton.styleFrom(
                foregroundColor: PinjaminColors.deepInk,
                backgroundColor: Colors.white.withValues(alpha: 0.72),
                padding: const EdgeInsets.symmetric(horizontal: 6),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ],
        ),
        if (widget.onOpenMyItems != null ||
            widget.onOpenNotifications != null ||
            widget.onOpenRentalRequests != null ||
            widget.onOpenRentalTransactions != null ||
            widget.onOpenAdminCategories != null)
          Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(
                spacing: 8,
                children: [
                  if (widget.onOpenMyItems != null)
                    TextButton.icon(
                      key: const Key('catalog.myItems'),
                      onPressed: widget.onOpenMyItems,
                      icon: const Icon(Icons.inventory_2_outlined, size: 18),
                      label: const Text('Barang Saya'),
                      style: TextButton.styleFrom(
                        foregroundColor: PinjaminColors.deepInk,
                        backgroundColor: Colors.white.withValues(alpha: 0.72),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  if (widget.onOpenNotifications != null)
                    TextButton.icon(
                      key: const Key('catalog.notifications'),
                      onPressed: widget.onOpenNotifications,
                      icon: const Icon(
                        Icons.notifications_none_rounded,
                        size: 18,
                      ),
                      label: const Text('Notifikasi'),
                      style: TextButton.styleFrom(
                        foregroundColor: PinjaminColors.deepInk,
                        backgroundColor: Colors.white.withValues(alpha: 0.72),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  if (widget.onOpenRentalRequests != null)
                    TextButton.icon(
                      key: const Key('catalog.rentalRequests'),
                      onPressed: widget.onOpenRentalRequests,
                      icon: const Icon(Icons.receipt_long_outlined, size: 18),
                      label: const Text('Pengajuan'),
                      style: TextButton.styleFrom(
                        foregroundColor: PinjaminColors.deepInk,
                        backgroundColor: Colors.white.withValues(alpha: 0.72),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  if (widget.onOpenRentalTransactions != null)
                    TextButton.icon(
                      key: const Key('catalog.rentalTransactions'),
                      onPressed: widget.onOpenRentalTransactions,
                      icon: const Icon(Icons.receipt_long_rounded, size: 18),
                      label: const Text('Transaksi'),
                      style: TextButton.styleFrom(
                        foregroundColor: PinjaminColors.deepInk,
                        backgroundColor: Colors.white.withValues(alpha: 0.72),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  if (widget.onOpenAdminCategories != null)
                    TextButton.icon(
                      key: const Key('catalog.adminCategories'),
                      onPressed: widget.onOpenAdminCategories,
                      icon: const Icon(Icons.category_outlined, size: 18),
                      label: const Text('Kelola kategori'),
                      style: TextButton.styleFrom(
                        foregroundColor: PinjaminColors.deepInk,
                        backgroundColor: Colors.white.withValues(alpha: 0.72),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildIntro(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Jelajahi barang',
          style: Theme.of(context).textTheme.headlineSmall
              ?.copyWith(fontSize: 27, color: PinjaminColors.deepInk),
        ),
        const SizedBox(height: 5),
        Text(
          'Temukan barang yang tersedia untuk dipinjam.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ],
    );
  }

  Widget _buildSearch() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const Key('catalog.searchInput'),
          controller: _searchController,
          maxLength: 100,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _searchItems(),
          decoration: InputDecoration(
            hintText: 'Cari barang',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: IconButton(
              key: const Key('catalog.clearSearch'),
              tooltip: 'Hapus pencarian',
              onPressed: _clearSearch,
              icon: const Icon(Icons.close_rounded),
            ),
          ),
        ),
        const SizedBox(height: 8),
        FilledButton.icon(
          key: const Key('catalog.search'),
          onPressed: _searchItems,
          icon: const Icon(Icons.search_rounded),
          label: const Text('Cari'),
          style: FilledButton.styleFrom(
            backgroundColor: PinjaminColors.deepInk,
            foregroundColor: Colors.white,
          ),
        ),
      ],
    );
  }

  Widget _buildError(BuildContext context) {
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
              _errorMessage!,
              key: const Key('catalog.error'),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: 17),
            FilledButton.icon(
              key: const Key('catalog.retry'),
              onPressed: () => _loadItems(search: _activeSearch),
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

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.inventory_2_outlined,
              size: 48,
              color: PinjaminColors.deepInk,
            ),
            const SizedBox(height: 13),
            Text(
              _activeSearch == null
                  ? 'Belum ada barang tersedia.'
                  : 'Tidak ada barang yang cocok dengan "$_activeSearch".',
              key: _activeSearch == null
                  ? const Key('catalog.empty')
                  : const Key('catalog.search.empty'),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: PinjaminColors.deepInk,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CatalogItemCard extends StatelessWidget {
  const _CatalogItemCard({
    required this.item,
    required this.authService,
    required this.index,
    required this.onTap,
  });

  final CatalogItem item;
  final AuthService authService;
  final int index;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final image = item.primaryImage;
    final reduceMotion = MediaQuery.of(context).disableAnimations;

    return TweenAnimationBuilder<double>(
      key: ValueKey('catalog.item.${item.id}'),
      tween: Tween(begin: reduceMotion ? 1 : 0.97, end: 1),
      duration: reduceMotion
          ? Duration.zero
          : Duration(milliseconds: 260 + (index.clamp(0, 5) * 45)),
      curve: Curves.easeOutCubic,
      builder: (context, scale, child) => Opacity(
        opacity: reduceMotion ? 1 : ((scale - 0.97) / 0.03).clamp(0, 1),
        child: Transform.scale(scale: scale, child: child),
      ),
      child: Card(
        clipBehavior: Clip.antiAlias,
        elevation: 3,
        color: Colors.white.withValues(alpha: 0.96),
        surfaceTintColor: Colors.transparent,
        shadowColor: PinjaminColors.deepInk.withValues(alpha: 0.13),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(23)),
        child: InkWell(
          key: Key('catalog.item.${item.id}.open'),
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 190,
                child: image == null
                    ? const _ItemImagePlaceholder()
                    : _AuthenticatedItemImage(
                        authService: authService,
                        image: image,
                      ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(17, 15, 17, 17),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            item.title,
                            key: Key('catalog.item.${item.id}.title'),
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(
                                  color: PinjaminColors.deepInk,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${formatDailyPrice(item.dailyPrice)} / hari',
                          textAlign: TextAlign.end,
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(
                                color: PinjaminColors.deepInk,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      item.description,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 12),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: PinjaminColors.warmSunsetPeach.withValues(
                          alpha: 0.34,
                        ),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 6,
                        ),
                        child: Text(
                          item.itemCondition.replaceAll('_', ' '),
                          style: Theme.of(context).textTheme.labelMedium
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
            ],
          ),
        ),
      ),
    );
  }
}

class _AuthenticatedItemImage extends StatefulWidget {
  const _AuthenticatedItemImage({
    required this.authService,
    required this.image,
  });

  final AuthService authService;
  final CatalogItemImage image;

  @override
  State<_AuthenticatedItemImage> createState() =>
      _AuthenticatedItemImageState();
}

class _AuthenticatedItemImageState extends State<_AuthenticatedItemImage> {
  late Future<Uint8List> _imageBytes;

  @override
  void initState() {
    super.initState();
    _loadImage();
  }

  @override
  void didUpdateWidget(covariant _AuthenticatedItemImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.image.url != widget.image.url ||
        oldWidget.authService != widget.authService) {
      _loadImage();
    }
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
        if (bytes == null) return const _ItemImagePlaceholder();

        return Image.memory(
          bytes,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) =>
              const _ItemImagePlaceholder(),
        );
      },
    );
  }
}

class _ItemImagePlaceholder extends StatelessWidget {
  const _ItemImagePlaceholder();

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: PinjaminColors.softLavenderWhite,
      child: Center(
        child: Icon(
          Icons.image_outlined,
          size: 42,
          color: PinjaminColors.deepInk.withValues(alpha: 0.45),
        ),
      ),
    );
  }
}
