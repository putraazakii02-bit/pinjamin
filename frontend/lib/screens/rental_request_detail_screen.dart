import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../auth/auth_service.dart';
import '../chat/conversation_realtime.dart';
import 'conversation_chat_screen.dart';
import '../theme/pinjamin_colors.dart';
import '../widgets/pinjamin_background.dart';

class RentalRequestDetailScreen extends StatefulWidget {
  const RentalRequestDetailScreen({
    super.key,
    required this.rentalRequestId,
    required this.user,
    required this.authService,
    required this.onBack,
    this.realtimeAdapter = const ReverbConversationRealtime(),
  });

  final String rentalRequestId;
  final AuthenticatedUser user;
  final AuthService authService;
  final VoidCallback onBack;
  final ConversationRealtimeAdapter realtimeAdapter;

  @override
  State<RentalRequestDetailScreen> createState() =>
      _RentalRequestDetailScreenState();
}

class _RentalRequestDetailScreenState extends State<RentalRequestDetailScreen> {
  final _counterFormKey = GlobalKey<FormState>();
  final _priceController = TextEditingController();
  final _messageController = TextEditingController();

  RentalRequestDetails? _details;
  RentalNegotiationDetails? _counterOffer;
  DateTime? _counterStartAt;
  DateTime? _counterDueAt;
  bool _isLoading = true;
  bool _isActing = false;
  String? _loadError;
  String? _actionError;

  @override
  void initState() {
    super.initState();
    _loadDetails();
  }

  @override
  void dispose() {
    _priceController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _loadDetails() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
      _actionError = null;
    });

    try {
      final details = await widget.authService.loadRentalRequestDetails(
        widget.rentalRequestId,
      );
      if (!mounted) return;
      setState(() {
        _details = details;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = _userFacingError(error);
      });
    }
  }

  String _userFacingError(Object error) {
    if (error is AuthFailure) return error.message;
    return 'Detail pengajuan belum dapat dimuat. Coba lagi.';
  }

  Future<void> _performAction(Future<void> Function() action) async {
    setState(() {
      _isActing = true;
      _actionError = null;
    });

    try {
      await action();
      if (!mounted) return;
      setState(() {
        _counterOffer = null;
        _counterStartAt = null;
        _counterDueAt = null;
      });
      await _loadDetails();
    } catch (error) {
      if (!mounted) return;
      setState(() => _actionError = _userFacingError(error));
    } finally {
      if (mounted) setState(() => _isActing = false);
    }
  }

  bool _canCancelRequest(RentalRequestDetails details) =>
      widget.user.role == 'student' &&
      widget.user.id == details.borrower.id &&
      (details.status == 'pending' || details.status == 'negotiating');

  Future<void> _confirmCancellation(RentalRequestDetails details) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Batalkan pengajuan?'),
        content: Text(
          'Pengajuan sewa untuk "${details.item.title}" akan dibatalkan.',
        ),
        actions: [
          TextButton(
            key: const Key('rentalRequestDetail.cancel.dismiss'),
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Kembali'),
          ),
          FilledButton(
            key: const Key('rentalRequestDetail.cancel.confirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Batalkan pengajuan'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    await _performAction(
      () => widget.authService.cancelRentalRequest(details.id),
    );
  }

  void _beginCounterOffer(RentalNegotiationDetails offer) {
    final now = DateTime.now();
    var startAt = offer.proposedStartAt.toLocal();
    if (startAt.isBefore(now)) {
      startAt = now.add(const Duration(minutes: 1));
    }
    var dueAt = offer.proposedDueAt.toLocal();
    final minimumDueAt = startAt.add(const Duration(hours: 24));
    if (dueAt.isBefore(minimumDueAt)) dueAt = minimumDueAt;

    setState(() {
      _counterOffer = offer;
      _counterStartAt = startAt;
      _counterDueAt = dueAt;
      _priceController.text = offer.proposedDailyPrice;
      _messageController.clear();
      _actionError = null;
    });
  }

  Future<void> _chooseDate({required bool isStart}) async {
    final current = isStart ? _counterStartAt! : _counterDueAt!;
    final earliest = isStart ? DateTime.now() : _counterStartAt!;
    final selectedDate = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(earliest.year, earliest.month, earliest.day),
      lastDate: DateTime(9999, 12, 31),
    );
    if (selectedDate == null || !mounted) return;

    final updated = DateTime(
      selectedDate.year,
      selectedDate.month,
      selectedDate.day,
      current.hour,
      current.minute,
    );
    setState(() {
      if (isStart) {
        _counterStartAt = updated;
      } else {
        _counterDueAt = updated;
      }
    });
  }

  Future<void> _chooseTime({required bool isStart}) async {
    final current = isStart ? _counterStartAt! : _counterDueAt!;
    final selectedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
    );
    if (selectedTime == null || !mounted) return;

    setState(() {
      if (isStart) {
        _counterStartAt = DateTime(
          current.year,
          current.month,
          current.day,
          selectedTime.hour,
          selectedTime.minute,
        );
      } else {
        _counterDueAt = DateTime(
          current.year,
          current.month,
          current.day,
          selectedTime.hour,
          selectedTime.minute,
        );
      }
    });
  }

  Future<void> _submitCounterOffer() async {
    if (!_counterFormKey.currentState!.validate()) return;
    final startAt = _counterStartAt!;
    final dueAt = _counterDueAt!;
    final now = DateTime.now();
    if (startAt.isBefore(now)) {
      setState(() => _actionError = 'Waktu mulai tidak boleh sebelum sekarang.');
      return;
    }
    if (dueAt.difference(startAt) < const Duration(hours: 24)) {
      setState(
        () => _actionError = 'Durasi peminjaman minimal 24 jam penuh.',
      );
      return;
    }

    final details = _details!;
    final offer = _counterOffer!;
    final message = _messageController.text;
    await _performAction(
      () => widget.authService.counterRentalNegotiation(
        rentalRequestId: details.id,
        negotiationId: offer.id,
        proposedDailyPrice: _priceController.text.trim(),
        proposedStartAt: startAt,
        proposedDueAt: dueAt,
        message: message.isEmpty ? null : message,
      ),
    );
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
                      key: const Key('rentalRequestDetail.back'),
                      onPressed: widget.onBack,
                      tooltip: 'Kembali ke pengajuan',
                      icon: const Icon(Icons.arrow_back_rounded),
                      color: PinjaminColors.deepInk,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Detail pengajuan',
                        key: const Key('rentalRequestDetail.title'),
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(fontSize: 26),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  child: _buildContent(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    if (_isLoading) {
      return const Center(
        key: Key('rentalRequestDetail.loading'),
        child: CircularProgressIndicator(
          color: PinjaminColors.deepInk,
          semanticsLabel: 'Memuat detail pengajuan',
        ),
      );
    }

    final error = _loadError;
    if (error != null) {
      return Center(
        key: const Key('rentalRequestDetail.errorState'),
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.cloud_off_rounded,
                size: 44,
                color: PinjaminColors.deepInk,
              ),
              const SizedBox(height: 12),
              Text(
                error,
                key: const Key('rentalRequestDetail.error'),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                key: const Key('rentalRequestDetail.retry'),
                onPressed: _loadDetails,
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

    final details = _details!;
    final actions = details.actionsFor(
      currentUserId: widget.user.id,
      currentUserRole: widget.user.role,
    );
    final pendingNegotiation = details.negotiations
        .where((negotiation) => negotiation.status == 'pending')
        .toList(growable: false);
    final pending = pendingNegotiation.length == 1
        ? pendingNegotiation.single
        : null;

    return ListView(
      key: const Key('rentalRequestDetail.content'),
      padding: const EdgeInsets.fromLTRB(18, 2, 18, 28),
      children: [
        if (widget.user.role == 'student' &&
            (details.owner.id == widget.user.id ||
                details.borrower.id == widget.user.id)) ...[
          FilledButton.icon(
            key: const Key('rentalRequestDetail.openConversation'),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ConversationChatScreen(
                    rentalRequestId: details.id,
                    user: widget.user,
                    authService: widget.authService,
                    realtimeAdapter: widget.realtimeAdapter,
                  ),
                ),
              );
            },
            icon: const Icon(Icons.chat_bubble_outline_rounded),
            label: const Text('Buka percakapan'),
            style: FilledButton.styleFrom(
              backgroundColor: PinjaminColors.powderBlue,
              foregroundColor: PinjaminColors.deepInk,
            ),
          ),
          const SizedBox(height: 12),
        ],
        _AnimatedDetailsCard(
          child: _buildRequestCard(context, details),
        ),
        const SizedBox(height: 12),
        _buildNegotiationsCard(context, details),
        if (_canCancelRequest(details)) ...[
          const SizedBox(height: 12),
          OutlinedButton.icon(
            key: const Key('rentalRequestDetail.cancel'),
            onPressed: _isActing ? null : () => _confirmCancellation(details),
            icon: const Icon(Icons.cancel_outlined),
            label: Text(_isActing ? 'Membatalkan...' : 'Batalkan pengajuan'),
            style: OutlinedButton.styleFrom(
              foregroundColor: PinjaminColors.deepInk,
              side: const BorderSide(color: PinjaminColors.powderBlue),
            ),
          ),
        ],
        if (pending != null &&
            (actions.canAccept || actions.canCounter || actions.canReject)) ...[
          const SizedBox(height: 12),
          _buildActionsCard(context, details, pending, actions),
        ],
        if (_actionError != null) ...[
          const SizedBox(height: 12),
          _buildActionError(context),
        ],
      ],
    );
  }

  Widget _buildRequestCard(
    BuildContext context,
    RentalRequestDetails details,
  ) {
    return _DetailCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  details.item.title,
                  key: const Key('rentalRequestDetail.itemTitle'),
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: PinjaminColors.deepInk,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              _StatusChip(
                key: const Key('rentalRequestDetail.requestStatus'),
                status: details.status,
              ),
            ],
          ),
          const SizedBox(height: 12),
          _DetailLine(label: 'Deskripsi', value: details.item.description),
          _DetailLine(
            label: 'Harga barang',
            value: 'Rp ${details.item.dailyPrice} / hari',
          ),
          _DetailLine(
            label: 'Kondisi',
            value: _conditionLabel(details.item.itemCondition),
          ),
          if (details.item.conditionNotes?.isNotEmpty == true)
            _DetailLine(
              label: 'Catatan kondisi',
              value: details.item.conditionNotes!,
            ),
          _DetailLine(label: 'Pemilik', value: details.owner.name),
          _DetailLine(label: 'Peminjam', value: details.borrower.name),
          if (details.requestMessage?.isNotEmpty == true)
            _DetailLine(
              label: 'Pesan pengajuan',
              value: details.requestMessage!,
            ),
        ],
      ),
    );
  }

  Widget _buildNegotiationsCard(
    BuildContext context,
    RentalRequestDetails details,
  ) {
    return _DetailCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Riwayat negosiasi',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: PinjaminColors.deepInk,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          if (details.negotiations.isEmpty)
            const Text('Belum ada data negosiasi.')
          else
            for (var index = 0; index < details.negotiations.length; index++)
              _buildNegotiationRow(
                context,
                details,
                details.negotiations[index],
                index,
              ),
        ],
      ),
    );
  }

  Widget _buildNegotiationRow(
    BuildContext context,
    RentalRequestDetails details,
    RentalNegotiationDetails negotiation,
    int index,
  ) {
    final proposer = negotiation.proposerId == details.owner.id
        ? details.owner.name
        : details.borrower.name;
    final isPending = negotiation.status == 'pending';
    return Container(
      key: Key('rentalRequestDetail.negotiation.${negotiation.id}'),
      margin: EdgeInsets.only(top: index == 0 ? 0 : 10),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: isPending
            ? PinjaminColors.warmSunsetPeach.withValues(alpha: 0.26)
            : PinjaminColors.softLavenderWhite,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Tawaran dari $proposer',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: PinjaminColors.deepInk,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              _StatusChip(status: negotiation.status),
            ],
          ),
          const SizedBox(height: 7),
          Text('Rp ${negotiation.proposedDailyPrice} / hari'),
          const SizedBox(height: 3),
          Text(
            'Mulai: ${_formatDateTime(context, negotiation.proposedStartAt)}',
          ),
          Text(
            'Selesai: ${_formatDateTime(context, negotiation.proposedDueAt)}',
          ),
          if (negotiation.message?.isNotEmpty == true) ...[
            const SizedBox(height: 7),
            Text(negotiation.message!),
          ],
          if (isPending) ...[
            const SizedBox(height: 5),
            Text(
              'Menunggu respons ${negotiation.proposerId == widget.user.id ? 'pihak lain' : 'Anda'}',
              key: const Key('rentalRequestDetail.pendingResponse'),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: PinjaminColors.deepInk,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildActionsCard(
    BuildContext context,
    RentalRequestDetails details,
    RentalNegotiationDetails pending,
    RentalNegotiationActionAvailability actions,
  ) {
    if (_counterOffer == pending) {
      return _buildCounterOfferForm(context);
    }

    return _DetailCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Respons penawaran',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: PinjaminColors.deepInk,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 12),
          if (actions.canAccept)
            FilledButton(
              key: const Key('rentalRequestDetail.accept'),
              onPressed: _isActing
                  ? null
                  : () => _performAction(
                      () => widget.authService.acceptRentalNegotiation(
                        rentalRequestId: details.id,
                        negotiationId: pending.id,
                      ),
                    ),
              style: FilledButton.styleFrom(
                backgroundColor: PinjaminColors.deepInk,
                foregroundColor: Colors.white,
              ),
              child: const Text('Terima penawaran'),
            ),
          if (actions.canCounter) ...[
            if (actions.canAccept) const SizedBox(height: 8),
            OutlinedButton(
              key: const Key('rentalRequestDetail.counter'),
              onPressed: _isActing ? null : () => _beginCounterOffer(pending),
              style: OutlinedButton.styleFrom(
                foregroundColor: PinjaminColors.deepInk,
                side: const BorderSide(color: PinjaminColors.powderBlue),
              ),
              child: const Text('Ajukan penawaran balik'),
            ),
          ],
          if (actions.canReject) ...[
            const SizedBox(height: 8),
            OutlinedButton(
              key: const Key('rentalRequestDetail.reject'),
              onPressed: _isActing
                  ? null
                  : () => _performAction(
                      () => widget.authService.rejectRentalNegotiation(
                        rentalRequestId: details.id,
                        negotiationId: pending.id,
                      ),
                    ),
              style: OutlinedButton.styleFrom(
                foregroundColor: PinjaminColors.deepInk,
              ),
              child: const Text('Tolak pengajuan'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCounterOfferForm(BuildContext context) {
    return _DetailCard(
      child: Form(
        key: _counterFormKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Penawaran balik',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: PinjaminColors.deepInk,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('rentalRequestDetail.counter.price'),
              controller: _priceController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
              ],
              decoration: const InputDecoration(
                labelText: 'Harga per hari (Rp)',
                border: OutlineInputBorder(),
              ),
              validator: _validatePrice,
            ),
            const SizedBox(height: 12),
            _dateTimeControls(
              context,
              label: 'Mulai',
              value: _counterStartAt!,
              dateKey: 'rentalRequestDetail.counter.startDate',
              timeKey: 'rentalRequestDetail.counter.startTime',
              isStart: true,
            ),
            const SizedBox(height: 8),
            _dateTimeControls(
              context,
              label: 'Selesai',
              value: _counterDueAt!,
              dateKey: 'rentalRequestDetail.counter.dueDate',
              timeKey: 'rentalRequestDetail.counter.dueTime',
              isStart: false,
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('rentalRequestDetail.counter.message'),
              controller: _messageController,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Pesan (opsional)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              key: const Key('rentalRequestDetail.counter.submit'),
              onPressed: _isActing ? null : _submitCounterOffer,
              style: FilledButton.styleFrom(
                backgroundColor: PinjaminColors.deepInk,
                foregroundColor: Colors.white,
              ),
              child: _isActing
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Kirim penawaran balik'),
            ),
            TextButton(
              key: const Key('rentalRequestDetail.counter.cancel'),
              onPressed: _isActing
                  ? null
                  : () => setState(() {
                      _counterOffer = null;
                      _actionError = null;
                    }),
              child: const Text('Batal'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dateTimeControls(
    BuildContext context, {
    required String label,
    required DateTime value,
    required String dateKey,
    required String timeKey,
    required bool isStart,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 5),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                key: Key(dateKey),
                onPressed: _isActing
                    ? null
                    : () => _chooseDate(isStart: isStart),
                icon: const Icon(Icons.calendar_today_rounded, size: 17),
                label: Text(
                  MaterialLocalizations.of(context).formatMediumDate(value),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton.icon(
              key: Key(timeKey),
              onPressed: _isActing
                  ? null
                  : () => _chooseTime(isStart: isStart),
              icon: const Icon(Icons.schedule_rounded, size: 17),
              label: Text(
                MaterialLocalizations.of(context).formatTimeOfDay(
                  TimeOfDay.fromDateTime(value),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  String? _validatePrice(String? value) {
    final candidate = value?.trim() ?? '';
    if (!RegExp(r'^\d+(?:\.\d{1,2})?$').hasMatch(candidate)) {
      return 'Masukkan harga dengan maksimal dua angka desimal.';
    }
    final price = double.tryParse(candidate);
    if (price == null || price <= 0 || price > 9999999999.99) {
      return 'Harga harus lebih dari 0 dan tidak melebihi batas.';
    }
    return null;
  }

  Widget _buildActionError(BuildContext context) {
    return DecoratedBox(
      key: const Key('rentalRequestDetail.actionError'),
      decoration: BoxDecoration(
        color: PinjaminColors.warmSunsetPeach.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Text(
          _actionError!,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: PinjaminColors.deepInk,
          ),
        ),
      ),
    );
  }
}

class _AnimatedDetailsCard extends StatelessWidget {
  const _AnimatedDetailsCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: reduceMotion ? 1 : 0.97, end: 1),
      duration: reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      builder: (context, scale, animatedChild) => Opacity(
        opacity: reduceMotion ? 1 : ((scale - 0.97) / 0.03).clamp(0, 1),
        child: Transform.scale(scale: scale, child: animatedChild),
      ),
      child: child,
    );
  }
}

class _DetailCard extends StatelessWidget {
  const _DetailCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 3,
      color: Colors.white.withValues(alpha: 0.96),
      surfaceTintColor: Colors.transparent,
      shadowColor: PinjaminColors.deepInk.withValues(alpha: 0.12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(21)),
      child: Padding(padding: const EdgeInsets.all(17), child: child),
    );
  }
}

class _DetailLine extends StatelessWidget {
  const _DetailLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 7),
      child: RichText(
        text: TextSpan(
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: PinjaminColors.deepInk,
          ),
          children: [
            TextSpan(
              text: '$label: ',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            TextSpan(text: value),
          ],
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({super.key, required this.status});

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
          _statusLabel(status),
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: PinjaminColors.deepInk,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

String _statusLabel(String status) {
  const labels = {
    'pending': 'Menunggu respons',
    'negotiating': 'Dalam negosiasi',
    'accepted': 'Disetujui',
    'rejected': 'Ditolak',
    'superseded': 'Digantikan',
    'cancelled': 'Dibatalkan',
    'expired': 'Kedaluwarsa',
  };
  return labels[status] ?? status.replaceAll('_', ' ');
}

String _conditionLabel(String condition) {
  const labels = {
    'new': 'Baru',
    'like_new': 'Seperti baru',
    'good': 'Baik',
    'fair': 'Cukup',
    'poor': 'Kurang baik',
  };
  return labels[condition] ?? condition.replaceAll('_', ' ');
}

String _formatDateTime(BuildContext context, DateTime value) {
  final localValue = value.toLocal();
  final date = MaterialLocalizations.of(context).formatMediumDate(localValue);
  final time = MaterialLocalizations.of(context).formatTimeOfDay(
    TimeOfDay.fromDateTime(localValue),
  );
  return '$date, $time';
}
