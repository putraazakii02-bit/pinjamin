import 'package:material_ui/material_ui.dart';

import '../auth/auth_service.dart';
import '../formatters/daily_price_formatter.dart';
import '../theme/pinjamin_colors.dart';
import '../widgets/pinjamin_background.dart';

enum _RentalTransactionsTab { borrower, owner }

class _RentalTransactionsTabState {
  _RentalTransactionsTabState({this.isLoading = false});

  bool isLoading;
  bool hasAttempted = false;
  String? errorMessage;
  List<RentalTransactionDetails> transactions = const [];
}

class RentalTransactionsScreen extends StatefulWidget {
  const RentalTransactionsScreen({
    super.key,
    required this.authService,
    required this.onBack,
    required this.onOpenTransaction,
  });

  final AuthService authService;
  final VoidCallback onBack;
  final ValueChanged<String> onOpenTransaction;

  @override
  State<RentalTransactionsScreen> createState() =>
      _RentalTransactionsScreenState();
}

class _RentalTransactionsScreenState extends State<RentalTransactionsScreen> {
  late final Map<_RentalTransactionsTab, _RentalTransactionsTabState>
  _tabStates;
  _RentalTransactionsTab _selectedTab = _RentalTransactionsTab.borrower;

  @override
  void initState() {
    super.initState();
    _tabStates = {
      _RentalTransactionsTab.borrower: _RentalTransactionsTabState(
        isLoading: true,
      ),
      _RentalTransactionsTab.owner: _RentalTransactionsTabState(),
    };
    _loadTransactions(
      _RentalTransactionsTab.borrower,
      updateLoadingState: false,
    );
  }

  Future<void> _loadTransactions(
    _RentalTransactionsTab tab, {
    bool updateLoadingState = true,
  }) async {
    final tabState = _tabStates[tab]!;
    if (updateLoadingState) {
      setState(() {
        tabState
          ..isLoading = true
          ..errorMessage = null
          ..hasAttempted = true;
      });
    } else {
      tabState.hasAttempted = true;
    }

    try {
      final transactions = switch (tab) {
        _RentalTransactionsTab.borrower =>
          await widget.authService.loadMyRentalTransactions(),
        _RentalTransactionsTab.owner =>
          await widget.authService.loadIncomingRentalTransactions(),
      };
      if (!mounted) return;
      setState(() {
        tabState
          ..transactions = transactions
          ..isLoading = false
          ..errorMessage = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        tabState
          ..isLoading = false
          ..errorMessage = error is AuthFailure
              ? error.message
              : 'Daftar transaksi belum dapat dimuat. Coba lagi.';
      });
    }
  }

  void _selectTab(_RentalTransactionsTab tab) {
    if (_selectedTab == tab) return;
    setState(() => _selectedTab = tab);
    final tabState = _tabStates[tab]!;
    if (!tabState.hasAttempted) {
      _loadTransactions(tab);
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
                      key: const Key('rentalTransactions.back'),
                      onPressed: widget.onBack,
                      tooltip: 'Kembali ke katalog',
                      icon: const Icon(Icons.arrow_back_rounded),
                      color: PinjaminColors.deepInk,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Transaksi',
                        key: const Key('rentalTransactions.title'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(fontSize: 26),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    Expanded(
                      child: _buildTabButton(
                        tab: _RentalTransactionsTab.borrower,
                        label: 'Saya pinjam',
                        keyName: 'rentalTransactions.tab.borrower',
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _buildTabButton(
                        tab: _RentalTransactionsTab.owner,
                        label: 'Barang saya',
                        keyName: 'rentalTransactions.tab.owner',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  switchInCurve: Curves.easeOut,
                  switchOutCurve: Curves.easeIn,
                  child: KeyedSubtree(
                    key: ValueKey(_selectedTab),
                    child: _buildTabContent(context, _selectedTab),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTabButton({
    required _RentalTransactionsTab tab,
    required String label,
    required String keyName,
  }) {
    final selected = _selectedTab == tab;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        key: Key(keyName),
        borderRadius: BorderRadius.circular(16),
        onTap: () => _selectTab(tab),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 8),
          decoration: BoxDecoration(
            color: selected
                ? PinjaminColors.deepInk
                : Colors.white.withValues(alpha: 0.78),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected
                  ? PinjaminColors.deepInk
                  : PinjaminColors.powderBlue.withValues(alpha: 0.55),
            ),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: selected ? Colors.white : PinjaminColors.deepInk,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTabContent(BuildContext context, _RentalTransactionsTab tab) {
    final tabState = _tabStates[tab]!;
    if (tabState.isLoading) {
      return const Center(
        key: Key('rentalTransactions.loading'),
        child: CircularProgressIndicator(
          color: PinjaminColors.deepInk,
          semanticsLabel: 'Memuat transaksi',
        ),
      );
    }

    final errorMessage = tabState.errorMessage;
    if (errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            key: const Key('rentalTransactions.errorState'),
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
                key: const Key('rentalTransactions.error'),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                key: const Key('rentalTransactions.retry'),
                onPressed: () => _loadTransactions(tab),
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

    if (tabState.transactions.isEmpty) {
      final emptyMessage = switch (tab) {
        _RentalTransactionsTab.borrower =>
          'Belum ada transaksi sebagai peminjam.',
        _RentalTransactionsTab.owner => 'Belum ada transaksi untuk barangmu.',
      };
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            key: Key('rentalTransactions.empty.${tab.name}'),
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.receipt_long_outlined,
                size: 46,
                color: PinjaminColors.deepInk,
              ),
              const SizedBox(height: 12),
              Text(
                emptyMessage,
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

    return ListView.separated(
      key: Key('rentalTransactions.list.${tab.name}'),
      padding: const EdgeInsets.fromLTRB(18, 3, 18, 24),
      itemCount: tabState.transactions.length,
      itemBuilder: (context, index) {
        final transaction = tabState.transactions[index];
        final otherParty = tab == _RentalTransactionsTab.borrower
            ? transaction.owner?.name
            : transaction.borrower?.name;
        return _RentalTransactionCard(
          transaction: transaction,
          otherPartyName: otherParty,
          index: index,
          onTap: () => widget.onOpenTransaction(transaction.id),
        );
      },
      separatorBuilder: (context, index) => const SizedBox(height: 12),
    );
  }
}

class _RentalTransactionCard extends StatelessWidget {
  const _RentalTransactionCard({
    required this.transaction,
    required this.otherPartyName,
    required this.index,
    required this.onTap,
  });

  final RentalTransactionDetails transaction;
  final String? otherPartyName;
  final int index;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    return TweenAnimationBuilder<double>(
      key: ValueKey('rentalTransactions.transaction.${transaction.id}'),
      tween: Tween(begin: reduceMotion ? 1 : 0.97, end: 1),
      duration: reduceMotion
          ? Duration.zero
          : Duration(milliseconds: 220 + (index.clamp(0, 5) * 35)),
      curve: Curves.easeOutCubic,
      builder: (context, scale, child) => Opacity(
        opacity: reduceMotion ? 1 : ((scale - 0.97) / 0.03).clamp(0, 1),
        child: Transform.scale(scale: scale, child: child),
      ),
      child: Card(
        elevation: 3,
        color: Colors.white.withValues(alpha: 0.96),
        surfaceTintColor: Colors.transparent,
        shadowColor: PinjaminColors.deepInk.withValues(alpha: 0.12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(21)),
        child: InkWell(
          key: Key('rentalTransactions.transaction.${transaction.id}.open'),
          onTap: onTap,
          borderRadius: BorderRadius.circular(21),
          child: Padding(
            padding: const EdgeInsets.all(17),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        transaction.item?.title ?? 'Nama barang tidak tersedia',
                        key: Key(
                          'rentalTransactions.transaction.${transaction.id}.item',
                        ),
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: PinjaminColors.deepInk,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _TransactionStatusBadge(status: transaction.status),
                  ],
                ),
                const SizedBox(height: 9),
                Text(
                  otherPartyName ?? 'Nama pengguna tidak tersedia',
                  key: Key(
                    'rentalTransactions.transaction.${transaction.id}.otherParty',
                  ),
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: PinjaminColors.deepInk,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${formatDailyPrice(transaction.agreedDailyPrice)} / hari · '
                  '${_formatTransactionDate(context, transaction.startAt)} – '
                  '${_formatTransactionDate(context, transaction.dueAt)}',
                  key: Key(
                    'rentalTransactions.transaction.${transaction.id}.summary',
                  ),
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: PinjaminColors.deepInk),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TransactionStatusBadge extends StatelessWidget {
  const _TransactionStatusBadge({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: PinjaminColors.warmSunsetPeach.withValues(alpha: 0.38),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Text(
          transactionStatusLabel(status),
          key: const Key('rentalTransactions.status'),
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: PinjaminColors.deepInk,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

String transactionStatusLabel(String status) {
  const labels = {
    'awaiting_payment': 'Menunggu pembayaran',
    'awaiting_payment_confirmation': 'Menunggu konfirmasi pembayaran',
    'awaiting_handover': 'Menunggu serah terima',
    'active': 'Sedang dipinjam',
    'overdue': 'Terlambat',
    'return_pending_confirmation': 'Menunggu konfirmasi pengembalian',
    'completed': 'Selesai',
    'cancelled': 'Dibatalkan',
    'disputed': 'Dalam sengketa',
  };
  return labels[status] ?? status.replaceAll('_', ' ');
}

String _formatTransactionDate(BuildContext context, DateTime value) {
  final local = value.toLocal();
  final localizations = MaterialLocalizations.of(context);
  return '${localizations.formatMediumDate(local)} '
      '${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(local))}';
}
