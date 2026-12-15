import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../auth/auth_service.dart';
import '../formatters/daily_price_formatter.dart';
import '../theme/pinjamin_colors.dart';
import '../widgets/pinjamin_background.dart';

class ItemDetailScreen extends StatefulWidget {
  const ItemDetailScreen({
    super.key,
    required this.itemId,
    required this.user,
    required this.authService,
    required this.onBack,
    this.clock,
  });

  final String itemId;
  final AuthenticatedUser user;
  final AuthService authService;
  final VoidCallback onBack;
  final DateTime Function()? clock;

  @override
  State<ItemDetailScreen> createState() => _ItemDetailScreenState();
}

class _ItemDetailScreenState extends State<ItemDetailScreen> {
  final _priceController = TextEditingController();
  final _requestMessageController = TextEditingController();
  late Future<CatalogItem> _itemFuture;
  DateTime? _proposedStartAt;
  DateTime? _proposedDueAt;
  _RentalRequestSummary? _submittedRequest;
  String? _priceError;
  String? _dateError;
  String? _requestError;
  bool _showRequestForm = false;
  bool _isSubmittingRequest = false;

  @override
  void initState() {
    super.initState();
    _loadItem();
  }

  @override
  void dispose() {
    _priceController.dispose();
    _requestMessageController.dispose();
    super.dispose();
  }

  DateTime _now() => widget.clock?.call() ?? DateTime.now();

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
                      '${formatDailyPrice(item.dailyPrice)} / hari',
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
                    if (_canSubmitRequest(item)) ...[
                      const SizedBox(height: 16),
                      if (_submittedRequest case final summary?)
                        _buildSubmissionConfirmation(context, summary)
                      else if (_showRequestForm)
                        _buildRequestForm(context)
                      else
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            key: const Key('itemDetail.request.open'),
                            onPressed: () => _beginRequest(item),
                            icon: const Icon(Icons.send_rounded),
                            label: const Text('Ajukan pinjaman'),
                            style: FilledButton.styleFrom(
                              backgroundColor: PinjaminColors.deepInk,
                              foregroundColor: Colors.white,
                            ),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  bool _canSubmitRequest(CatalogItem item) {
    return widget.user.role == 'student' && widget.user.id != item.ownerId;
  }

  void _beginRequest(CatalogItem item) {
    final now = _now().toLocal();
    final proposedStartAt = DateTime(
      now.year,
      now.month,
      now.day,
      now.hour,
      now.minute,
    ).add(const Duration(minutes: 1));

    setState(() {
      _priceController.text = item.dailyPrice;
      _requestMessageController.clear();
      _proposedStartAt = proposedStartAt;
      _proposedDueAt = proposedStartAt.add(const Duration(hours: 24));
      _priceError = null;
      _dateError = null;
      _requestError = null;
      _showRequestForm = true;
    });
  }

  Widget _buildRequestForm(BuildContext context) {
    final proposedStartAt = _proposedStartAt!;
    final proposedDueAt = _proposedDueAt!;

    return Card(
      key: const Key('itemDetail.request.form'),
      elevation: 2,
      color: PinjaminColors.softLavenderWhite.withValues(alpha: 0.96),
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Ajukan pinjaman',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: PinjaminColors.deepInk,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              key: const Key('itemDetail.request.price'),
              controller: _priceController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Harga tawaran per hari',
                prefixText: 'Rp ',
              ),
              onChanged: (_) {
                if (_priceError != null) {
                  setState(() => _priceError = null);
                }
              },
            ),
            if (_priceError != null) ...[
              const SizedBox(height: 5),
              Text(
                _priceError!,
                key: const Key('itemDetail.request.price.error'),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 12),
            OutlinedButton.icon(
              key: const Key('itemDetail.request.startAt'),
              onPressed: _isSubmittingRequest
                  ? null
                  : () => _selectDateTime(isStart: true),
              icon: const Icon(Icons.event_available_outlined),
              label: Text('Mulai: ${_formatLocalDateTime(proposedStartAt)}'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const Key('itemDetail.request.dueAt'),
              onPressed: _isSubmittingRequest
                  ? null
                  : () => _selectDateTime(isStart: false),
              icon: const Icon(Icons.event_outlined),
              label: Text('Selesai: ${_formatLocalDateTime(proposedDueAt)}'),
            ),
            if (_dateError != null) ...[
              const SizedBox(height: 5),
              Text(
                _dateError!,
                key: const Key('itemDetail.request.date.error'),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              key: const Key('itemDetail.request.message'),
              controller: _requestMessageController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Pesan (opsional)',
                alignLabelWithHint: true,
              ),
            ),
            if (_requestError != null) ...[
              const SizedBox(height: 12),
              Text(
                _requestError!,
                key: const Key('itemDetail.request.error'),
                textAlign: TextAlign.center,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 14),
            FilledButton(
              key: const Key('itemDetail.request.submit'),
              onPressed: _isSubmittingRequest
                  ? null
                  : () => _submitRentalRequest(),
              style: FilledButton.styleFrom(
                backgroundColor: PinjaminColors.deepInk,
                foregroundColor: Colors.white,
              ),
              child: _isSubmittingRequest
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Kirim pengajuan'),
            ),
            TextButton(
              key: const Key('itemDetail.request.cancel'),
              onPressed: _isSubmittingRequest
                  ? null
                  : () => setState(() => _showRequestForm = false),
              child: const Text('Batal'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSubmissionConfirmation(
    BuildContext context,
    _RentalRequestSummary summary,
  ) {
    return Card(
      key: const Key('itemDetail.request.success'),
      color: PinjaminColors.softLavenderWhite,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Pengajuan terkirim, menunggu respons pemilik.',
              key: const Key('itemDetail.request.success.message'),
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: PinjaminColors.deepInk,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 12),
            Text('Harga tawaran: ${formatDailyPrice(summary.price)} / hari'),
            const SizedBox(height: 5),
            Text('Mulai: ${_formatLocalDateTime(summary.startAt)}'),
            const SizedBox(height: 5),
            Text('Selesai: ${_formatLocalDateTime(summary.dueAt)}'),
            const SizedBox(height: 14),
            FilledButton(
              key: const Key('itemDetail.request.success.back'),
              onPressed: widget.onBack,
              style: FilledButton.styleFrom(
                backgroundColor: PinjaminColors.deepInk,
                foregroundColor: Colors.white,
              ),
              child: const Text('Kembali ke katalog'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _selectDateTime({required bool isStart}) async {
    final current = isStart ? _proposedStartAt! : _proposedDueAt!;
    final minimum = isStart
        ? _now().toLocal()
        : _proposedStartAt!.add(const Duration(hours: 24));
    final firstDate = DateTime(minimum.year, minimum.month, minimum.day);
    final currentDate = DateTime(current.year, current.month, current.day);
    final selectedDate = await showDatePicker(
      context: context,
      initialDate: currentDate.isBefore(firstDate) ? firstDate : currentDate,
      firstDate: firstDate,
      lastDate: DateTime(9999, 12, 31),
    );
    if (selectedDate == null || !mounted) return;

    final selectedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
    );
    if (selectedTime == null || !mounted) return;

    final selected = DateTime(
      selectedDate.year,
      selectedDate.month,
      selectedDate.day,
      selectedTime.hour,
      selectedTime.minute,
    );

    setState(() {
      if (isStart) {
        _proposedStartAt = selected;
        final minimumDueAt = selected.add(const Duration(hours: 24));
        if (_proposedDueAt!.isBefore(minimumDueAt)) {
          _proposedDueAt = minimumDueAt;
        }
      } else {
        _proposedDueAt = selected;
      }
      _dateError = null;
      _requestError = null;
    });
  }

  Future<void> _submitRentalRequest() async {
    final priceError = _validateRentalPrice(_priceController.text);
    final startAt = _proposedStartAt!;
    final dueAt = _proposedDueAt!;
    final dateError = rentalRequestDateError(
      startAt: startAt,
      dueAt: dueAt,
      now: _now(),
    );

    if (priceError != null || dateError != null) {
      setState(() {
        _priceError = priceError;
        _dateError = dateError;
        _requestError = null;
      });
      return;
    }

    final price = _normalizeRentalPrice(_priceController.text);
    setState(() {
      _isSubmittingRequest = true;
      _priceError = null;
      _dateError = null;
      _requestError = null;
    });

    try {
      await widget.authService.submitRentalRequest(
        itemId: widget.itemId,
        proposedDailyPrice: price,
        proposedStartAt: startAt,
        proposedDueAt: dueAt,
        requestMessage: _requestMessageController.text,
      );
      if (!mounted) return;
      setState(() {
        _isSubmittingRequest = false;
        _showRequestForm = false;
        _submittedRequest = _RentalRequestSummary(
          price: price,
          startAt: startAt,
          dueAt: dueAt,
        );
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isSubmittingRequest = false;
        _requestError = error is AuthFailure
            ? error.message
            : 'Pengajuan belum dapat dikirim. Coba lagi.';
      });
    }
  }

  String? _validateRentalPrice(String rawPrice) {
    final match = RegExp(r'^(\d+)(?:\.(\d{1,2}))?$')
        .firstMatch(rawPrice.trim());
    if (match == null) {
      return 'Masukkan harga lebih dari 0 dengan maksimal 2 angka desimal.';
    }

    final whole = BigInt.parse(match.group(1)!);
    final fraction = (match.group(2) ?? '').padRight(2, '0');
    final cents = whole * BigInt.from(100) + BigInt.parse(fraction);

    if (cents <= BigInt.zero) {
      return 'Harga tawaran harus lebih dari 0.';
    }
    if (cents > BigInt.from(999999999999)) {
      return 'Harga tawaran melebihi batas maksimum.';
    }

    return null;
  }

  String _normalizeRentalPrice(String rawPrice) {
    final match = RegExp(r'^(\d+)(?:\.(\d{1,2}))?$')
        .firstMatch(rawPrice.trim())!;
    final whole = BigInt.parse(match.group(1)!);
    final fraction = (match.group(2) ?? '').padRight(2, '0');
    return '$whole.$fraction';
  }

  String _formatLocalDateTime(DateTime dateTime) {
    final local = dateTime.toLocal();
    String twoDigits(int value) => value.toString().padLeft(2, '0');

    return '${twoDigits(local.day)}/${twoDigits(local.month)}/${local.year} '
        '${twoDigits(local.hour)}:${twoDigits(local.minute)}';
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

String? rentalRequestDateError({
  required DateTime startAt,
  required DateTime dueAt,
  required DateTime now,
}) {
  final startUtc = startAt.toUtc();
  final dueUtc = dueAt.toUtc();

  if (startUtc.isBefore(now.toUtc())) {
    return 'Waktu mulai harus sekarang atau waktu mendatang.';
  }
  if (!dueUtc.isAfter(startUtc)) {
    return 'Waktu selesai harus setelah waktu mulai.';
  }
  if (dueUtc.difference(startUtc) < const Duration(hours: 24)) {
    return 'Durasi peminjaman minimal 24 jam penuh.';
  }

  return null;
}

class _RentalRequestSummary {
  const _RentalRequestSummary({
    required this.price,
    required this.startAt,
    required this.dueAt,
  });

  final String price;
  final DateTime startAt;
  final DateTime dueAt;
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
