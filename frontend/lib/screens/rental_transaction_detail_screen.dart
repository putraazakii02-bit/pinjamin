import 'package:material_ui/material_ui.dart';

import '../auth/auth_service.dart';
import '../theme/pinjamin_colors.dart';
import '../widgets/pinjamin_background.dart';
import 'rental_transactions_screen.dart' show transactionStatusLabel;

class RentalTransactionDetailScreen extends StatefulWidget {
  const RentalTransactionDetailScreen({
    super.key,
    required this.transactionId,
    required this.authService,
    required this.onBack,
  });

  final String transactionId;
  final AuthService authService;
  final VoidCallback onBack;

  @override
  State<RentalTransactionDetailScreen> createState() =>
      _RentalTransactionDetailScreenState();
}

class _RentalTransactionDetailScreenState
    extends State<RentalTransactionDetailScreen> {
  RentalTransactionDetails? _transaction;
  String? _errorMessage;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadTransaction();
  }

  Future<void> _loadTransaction() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final transaction = await widget.authService.loadRentalTransactionDetails(
        widget.transactionId,
      );
      if (!mounted) return;
      setState(() {
        _transaction = transaction;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = error is AuthFailure
            ? error.message
            : 'Detail transaksi belum dapat dimuat. Coba lagi.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PinjaminBackground(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 20, 12),
                child: Row(
                  children: [
                    IconButton(
                      key: const Key('rentalTransactionDetail.back'),
                      onPressed: widget.onBack,
                      tooltip: 'Kembali ke daftar transaksi',
                      icon: const Icon(Icons.arrow_back_rounded),
                      color: PinjaminColors.deepInk,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Detail transaksi',
                        key: const Key('rentalTransactionDetail.title'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(fontSize: 26),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(child: _buildBody(context)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_isLoading) {
      return const Center(
        key: Key('rentalTransactionDetail.loading'),
        child: CircularProgressIndicator(
          color: PinjaminColors.deepInk,
          semanticsLabel: 'Memuat detail transaksi',
        ),
      );
    }

    final errorMessage = _errorMessage;
    if (errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            key: const Key('rentalTransactionDetail.errorState'),
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.cloud_off_rounded,
                size: 44,
                color: PinjaminColors.deepInk,
              ),
              const SizedBox(height: 12),
              Text(
                errorMessage,
                key: const Key('rentalTransactionDetail.error'),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                key: const Key('rentalTransactionDetail.retry'),
                onPressed: _loadTransaction,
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

    final transaction = _transaction!;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 180),
      child: ListView(
        key: const Key('rentalTransactionDetail.content'),
        padding: const EdgeInsets.fromLTRB(18, 3, 18, 28),
        children: [
          Card(
            elevation: 3,
            color: Colors.white.withValues(alpha: 0.96),
            surfaceTintColor: Colors.transparent,
            shadowColor: PinjaminColors.deepInk.withValues(alpha: 0.12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
            ),
            child: Padding(
              padding: const EdgeInsets.all(19),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    transaction.item?.title ?? 'Nama barang tidak tersedia',
                    key: const Key('rentalTransactionDetail.item'),
                    style: Theme.of(context).textTheme.headlineSmall
                        ?.copyWith(color: PinjaminColors.deepInk, fontSize: 24),
                  ),
                  const SizedBox(height: 12),
                  _TransactionStatusBadge(
                    status: transaction.status,
                    key: const Key('rentalTransactionDetail.status'),
                  ),
                  const SizedBox(height: 18),
                  _DetailRow(
                    label: 'Pemilik',
                    value: transaction.owner?.name ?? 'Tidak tersedia',
                    keyName: 'rentalTransactionDetail.owner',
                  ),
                  _DetailRow(
                    label: 'Peminjam',
                    value: transaction.borrower?.name ?? 'Tidak tersedia',
                    keyName: 'rentalTransactionDetail.borrower',
                  ),
                  if (transaction.item?.description case final description?)
                    _DetailRow(
                      label: 'Deskripsi barang',
                      value: description,
                      keyName: 'rentalTransactionDetail.description',
                    ),
                  _DetailRow(
                    label: 'Harga per hari',
                    value: 'Rp ${transaction.agreedDailyPrice}',
                    keyName: 'rentalTransactionDetail.dailyPrice',
                  ),
                  _DetailRow(
                    label: 'Total harga',
                    value: 'Rp ${transaction.totalPrice}',
                    keyName: 'rentalTransactionDetail.totalPrice',
                  ),
                  _DetailRow(
                    label: 'Mulai',
                    value: _formatDateTime(context, transaction.startAt),
                    keyName: 'rentalTransactionDetail.startAt',
                  ),
                  _DetailRow(
                    label: 'Jatuh tempo',
                    value: _formatDateTime(context, transaction.dueAt),
                    keyName: 'rentalTransactionDetail.dueAt',
                  ),
                  _optionalDateRow(
                    label: 'Penyerahan dikonfirmasi pemilik',
                    value: transaction.ownerHandoverConfirmedAt,
                    keyName: 'rentalTransactionDetail.ownerHandoverAt',
                  ),
                  _optionalDateRow(
                    label: 'Penerimaan dikonfirmasi peminjam',
                    value: transaction.borrowerReceivedConfirmedAt,
                    keyName: 'rentalTransactionDetail.borrowerReceivedAt',
                  ),
                  _optionalDateRow(
                    label: 'Pengembalian dimulai',
                    value: transaction.borrowerReturnedAt,
                    keyName: 'rentalTransactionDetail.borrowerReturnedAt',
                  ),
                  _optionalDateRow(
                    label: 'Penerimaan pengembalian pemilik',
                    value: transaction.ownerReturnReceivedAt,
                    keyName: 'rentalTransactionDetail.ownerReturnReceivedAt',
                  ),
                  _optionalDateRow(
                    label: 'Waktu terlambat',
                    value: transaction.overdueAt,
                    keyName: 'rentalTransactionDetail.overdueAt',
                  ),
                  _optionalDateRow(
                    label: 'Waktu selesai',
                    value: transaction.completedAt,
                    keyName: 'rentalTransactionDetail.completedAt',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _optionalDateRow({
    required String label,
    required DateTime? value,
    required String keyName,
  }) {
    if (value == null) return const SizedBox.shrink();
    return _DetailRow(
      label: label,
      value: _formatDateTime(context, value),
      keyName: keyName,
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
    required this.keyName,
  });

  final String label;
  final String value;
  final String keyName;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: PinjaminColors.deepInk.withValues(alpha: 0.72),
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            key: Key(keyName),
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              color: PinjaminColors.deepInk,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _TransactionStatusBadge extends StatelessWidget {
  const _TransactionStatusBadge({super.key, required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: PinjaminColors.warmSunsetPeach.withValues(alpha: 0.38),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        child: Text(
          transactionStatusLabel(status),
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
            color: PinjaminColors.deepInk,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

String _formatDateTime(BuildContext context, DateTime value) {
  final local = value.toLocal();
  final localizations = MaterialLocalizations.of(context);
  return '${localizations.formatMediumDate(local)}, '
      '${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(local))}';
}
