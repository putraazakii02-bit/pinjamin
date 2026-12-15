import 'package:material_ui/material_ui.dart';

import '../auth/auth_service.dart';
import '../formatters/daily_price_formatter.dart';
import '../theme/pinjamin_colors.dart';
import '../widgets/pinjamin_background.dart';

enum _RentalRequestsTab { submitted, incoming }

class _RentalRequestsTabState {
  _RentalRequestsTabState({this.isLoading = false});

  bool isLoading;
  bool hasAttempted = false;
  String? errorMessage;
  List<RentalRequestSummary> requests = const [];
}

class RentalRequestsScreen extends StatefulWidget {
  const RentalRequestsScreen({
    super.key,
    required this.authService,
    required this.onBack,
    required this.onOpenRequest,
  });

  final AuthService authService;
  final VoidCallback onBack;
  final ValueChanged<String> onOpenRequest;

  @override
  State<RentalRequestsScreen> createState() => _RentalRequestsScreenState();
}

class _RentalRequestsScreenState extends State<RentalRequestsScreen> {
  late final Map<_RentalRequestsTab, _RentalRequestsTabState> _tabStates;
  _RentalRequestsTab _selectedTab = _RentalRequestsTab.submitted;

  @override
  void initState() {
    super.initState();
    _tabStates = {
      _RentalRequestsTab.submitted: _RentalRequestsTabState(isLoading: true),
      _RentalRequestsTab.incoming: _RentalRequestsTabState(),
    };
    _loadRequests(_RentalRequestsTab.submitted, updateLoadingState: false);
  }

  Future<void> _loadRequests(
    _RentalRequestsTab tab, {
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
      final requests = switch (tab) {
        _RentalRequestsTab.submitted =>
          await widget.authService.loadMyRentalRequests(),
        _RentalRequestsTab.incoming =>
          await widget.authService.loadIncomingRentalRequests(),
      };
      if (!mounted) return;
      setState(() {
        tabState
          ..requests = requests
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
              : 'Daftar pengajuan belum dapat dimuat. Coba lagi.';
      });
    }
  }

  void _selectTab(_RentalRequestsTab tab) {
    if (_selectedTab == tab) return;
    setState(() => _selectedTab = tab);
    final tabState = _tabStates[tab]!;
    if (!tabState.hasAttempted) {
      _loadRequests(tab);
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
                      key: const Key('rentalRequests.back'),
                      onPressed: widget.onBack,
                      tooltip: 'Kembali ke katalog',
                      icon: const Icon(Icons.arrow_back_rounded),
                      color: PinjaminColors.deepInk,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Pengajuan',
                      key: const Key('rentalRequests.title'),
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontSize: 26),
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
                        context,
                        tab: _RentalRequestsTab.submitted,
                        label: 'Saya ajukan',
                        keyName: 'rentalRequests.tab.submitted',
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _buildTabButton(
                        context,
                        tab: _RentalRequestsTab.incoming,
                        label: 'Masuk',
                        keyName: 'rentalRequests.tab.incoming',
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

  Widget _buildTabButton(
    BuildContext context, {
    required _RentalRequestsTab tab,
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

  Widget _buildTabContent(BuildContext context, _RentalRequestsTab tab) {
    final tabState = _tabStates[tab]!;
    if (tabState.isLoading) {
      return const Center(
        key: Key('rentalRequests.loading'),
        child: CircularProgressIndicator(
          color: PinjaminColors.deepInk,
          semanticsLabel: 'Memuat pengajuan',
        ),
      );
    }

    final errorMessage = tabState.errorMessage;
    if (errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            key: const Key('rentalRequests.errorState'),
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
                key: const Key('rentalRequests.error'),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                key: const Key('rentalRequests.retry'),
                onPressed: () => _loadRequests(tab),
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

    if (tabState.requests.isEmpty) {
      final emptyMessage = switch (tab) {
        _RentalRequestsTab.submitted => 'Belum ada pengajuan yang kamu ajukan.',
        _RentalRequestsTab.incoming => 'Belum ada pengajuan masuk.',
      };
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            key: Key('rentalRequests.empty.${tab.name}'),
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.inbox_outlined,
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
      key: Key('rentalRequests.list.${tab.name}'),
      padding: const EdgeInsets.fromLTRB(18, 3, 18, 24),
      itemCount: tabState.requests.length,
      itemBuilder: (context, index) => _RentalRequestCard(
        request: tabState.requests[index],
        otherPartyName: tab == _RentalRequestsTab.submitted
            ? tabState.requests[index].ownerName
            : tabState.requests[index].borrowerName,
        index: index,
        onTap: () => widget.onOpenRequest(tabState.requests[index].id),
      ),
      separatorBuilder: (context, index) => const SizedBox(height: 12),
    );
  }
}

class _RentalRequestCard extends StatelessWidget {
  const _RentalRequestCard({
    required this.request,
    required this.otherPartyName,
    required this.index,
    required this.onTap,
  });

  final RentalRequestSummary request;
  final String? otherPartyName;
  final int index;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    final negotiation = request.latestNegotiation;

    return TweenAnimationBuilder<double>(
      key: ValueKey('rentalRequests.request.${request.id}'),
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
          key: Key('rentalRequests.request.${request.id}.open'),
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
                        request.itemTitle ?? 'Nama barang tidak tersedia',
                        key: Key('rentalRequests.request.${request.id}.item'),
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: PinjaminColors.deepInk,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: PinjaminColors.warmSunsetPeach.withValues(
                          alpha: 0.38,
                        ),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        child: Text(
                          _requestStatusLabel(request.status),
                          key: Key(
                            'rentalRequests.request.${request.id}.status',
                          ),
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
                const SizedBox(height: 9),
                Text(
                  otherPartyName ?? 'Nama pengguna tidak tersedia',
                  key: Key('rentalRequests.request.${request.id}.otherParty'),
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: PinjaminColors.deepInk,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (negotiation != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: PinjaminColors.softLavenderWhite,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      'Negosiasi terakhir: ${formatDailyPrice(negotiation.proposedDailyPrice)} / hari · ${_requestStatusLabel(negotiation.status)}',
                      key: Key(
                        'rentalRequests.request.${request.id}.negotiation',
                      ),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: PinjaminColors.deepInk,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _requestStatusLabel(String status) {
  const labels = {
    'pending': 'Menunggu respons',
    'negotiating': 'Dalam negosiasi',
    'accepted': 'Disetujui',
    'rejected': 'Ditolak',
    'cancelled': 'Dibatalkan',
    'expired': 'Kedaluwarsa',
  };
  return labels[status] ?? status.replaceAll('_', ' ');
}
