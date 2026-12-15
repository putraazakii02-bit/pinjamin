import 'package:material_ui/material_ui.dart';

import '../auth/auth_service.dart';
import '../formatters/daily_price_formatter.dart';
import '../theme/pinjamin_colors.dart';

typedef ExtensionDueAtPicker = Future<DateTime?> Function(
  DateTime earliestDueAt,
);

class RentalExtensionSection extends StatefulWidget {
  const RentalExtensionSection({
    super.key,
    required this.transaction,
    required this.user,
    required this.authService,
    required this.onMutationSuccess,
    required this.pickPaymentProof,
    required this.onViewPaymentProof,
    this.pickProposedDueAt,
  });

  final RentalTransactionDetails transaction;
  final AuthenticatedUser user;
  final AuthService authService;
  final Future<void> Function() onMutationSuccess;
  final Future<PaymentProofFile?> Function() pickPaymentProof;
  final Future<void> Function(RentalPayment payment) onViewPaymentProof;
  final ExtensionDueAtPicker? pickProposedDueAt;

  @override
  State<RentalExtensionSection> createState() => _RentalExtensionSectionState();
}

class _RentalExtensionSectionState extends State<RentalExtensionSection> {
  List<RentalExtensionDetails> _extensions = const [];
  List<RentalPayment> _payments = const [];
  bool _isLoading = true;
  bool _isActing = false;
  String? _loadError;
  String? _actionError;
  String? _activeAction;
  String? _proofLoadingPaymentId;
  DateTime? _selectedProposedDueAt;
  String _paymentMethod = 'cash';
  PaymentProofFile? _selectedProof;
  final TextEditingController _paymentNoteController = TextEditingController();
  final TextEditingController _rejectionNoteController =
      TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void didUpdateWidget(covariant RentalExtensionSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.transaction.id != widget.transaction.id) {
      _loadData();
    }
  }

  @override
  void dispose() {
    _paymentNoteController.dispose();
    _rejectionNoteController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      final extensions = await widget.authService.loadRentalExtensions(
        widget.transaction.id,
      );
      final payments = await widget.authService.loadRentalExtensionPayments(
        widget.transaction.id,
      );
      if (!mounted) return;
      setState(() {
        _extensions = extensions;
        _payments = payments;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = error is AuthFailure
            ? error.message
            : 'Riwayat extension belum dapat dimuat. Coba lagi.';
      });
    }
  }

  Future<void> _runAction(
    String actionKey,
    Future<void> Function() action,
  ) async {
    if (_isActing) return;
    setState(() {
      _isActing = true;
      _activeAction = actionKey;
      _actionError = null;
    });
    try {
      await action();
      if (!mounted) return;
      await widget.onMutationSuccess();
      if (!mounted) return;
      await _loadData();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _actionError = error is AuthFailure
            ? error.message
            : 'Tindakan extension belum dapat diproses. Coba lagi.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isActing = false;
          _activeAction = null;
        });
      }
    }
  }

  Future<void> _chooseProposedDueAt() async {
    final earliestDueAt = widget.transaction.dueAt.add(
      const Duration(hours: 24),
    );
    final selected = widget.pickProposedDueAt == null
        ? await _showDueAtPicker(earliestDueAt)
        : await widget.pickProposedDueAt!(earliestDueAt);
    if (!mounted || selected == null) return;
    setState(() {
      _selectedProposedDueAt = selected;
      _actionError = null;
    });
  }

  Future<DateTime?> _showDueAtPicker(DateTime earliestDueAt) async {
    final earliestLocal = earliestDueAt.toLocal();
    final firstDate = DateTime(
      earliestLocal.year,
      earliestLocal.month,
      earliestLocal.day,
    );
    final current = _selectedProposedDueAt?.toLocal() ?? earliestLocal;
    final selectedDate = await showDatePicker(
      context: context,
      initialDate: current.isBefore(firstDate)
          ? firstDate
          : DateTime(current.year, current.month, current.day),
      firstDate: firstDate,
      lastDate: DateTime(9999, 12, 31),
    );
    if (selectedDate == null || !mounted) return null;

    final selectedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
    );
    if (selectedTime == null || !mounted) return null;
    return DateTime(
      selectedDate.year,
      selectedDate.month,
      selectedDate.day,
      selectedTime.hour,
      selectedTime.minute,
    );
  }

  Future<void> _submitExtension() async {
    final proposedDueAt = _selectedProposedDueAt;
    if (proposedDueAt == null) return;
    final earliestDueAt = widget.transaction.dueAt.add(
      const Duration(hours: 24),
    );
    if (proposedDueAt.isBefore(earliestDueAt)) {
      setState(
        () => _actionError =
            'Tanggal extension harus minimal 24 jam setelah jatuh tempo.',
      );
      return;
    }
    await _runAction('submit', () async {
      await widget.authService.submitRentalExtension(
        transactionId: widget.transaction.id,
        proposedDueAt: proposedDueAt,
      );
      _selectedProposedDueAt = null;
    });
  }

  Future<void> _choosePaymentProof() async {
    try {
      final proof = await widget.pickPaymentProof();
      if (!mounted || proof == null) return;
      final extension = proof.name.split('.').last.toLowerCase();
      if (!const {'jpg', 'jpeg', 'png', 'pdf'}.contains(extension)) {
        setState(
          () => _actionError = 'Format bukti harus JPG, JPEG, PNG, atau PDF.',
        );
        return;
      }
      if (proof.bytes.length > 5 * 1024 * 1024) {
        setState(() => _actionError = 'Ukuran bukti maksimal 5 MB.');
        return;
      }
      setState(() {
        _selectedProof = proof;
        _actionError = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _actionError = error is AuthFailure
            ? error.message
            : 'File bukti pembayaran tidak dapat dipilih.';
      });
    }
  }

  Future<void> _viewPaymentProof(RentalPayment payment) async {
    setState(() {
      _proofLoadingPaymentId = payment.id;
      _actionError = null;
    });
    try {
      await widget.onViewPaymentProof(payment);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _actionError = error is AuthFailure
            ? error.message
            : 'Bukti pembayaran belum dapat dimuat. Coba lagi.';
      });
    } finally {
      if (mounted) setState(() => _proofLoadingPaymentId = null);
    }
  }

  bool get _requiresPaymentProof => _paymentMethod != 'cash';

  bool get _canSubmitPayment =>
      !_isActing && (!_requiresPaymentProof || _selectedProof != null);

  Future<void> _reportPayment(RentalExtensionDetails extension) async {
    if (_requiresPaymentProof && _selectedProof == null) {
      setState(() => _actionError = 'Pilih bukti pembayaran terlebih dahulu.');
      return;
    }
    await _runAction('report-${extension.id}', () async {
      await widget.authService.reportRentalExtensionPayment(
        transactionId: widget.transaction.id,
        extensionId: extension.id,
        paymentMethod: _paymentMethod,
        paymentNote: _paymentNoteController.text,
        proof: _selectedProof,
      );
      _selectedProof = null;
      _paymentNoteController.clear();
    });
  }

  bool get _isStudent => widget.user.role == 'student';

  bool get _isReturnClosed =>
      widget.transaction.status == 'return_pending_confirmation' ||
      widget.transaction.status == 'completed';

  bool get _canBorrowerPropose {
    final transaction = widget.transaction;
    if (!_isStudent ||
        widget.user.id != transaction.borrowerId ||
        transaction.status != 'active' ||
        !transaction.dueAt.isAfter(DateTime.now()) ||
        _isReturnClosed) {
      return false;
    }
    return !_extensions.any((extension) {
      if (extension.status != 'pending' && extension.status != 'accepted') {
        return false;
      }
      return !_payments.any(
        (payment) =>
            payment.extensionId == extension.id &&
            payment.paymentStatus == 'confirmed',
      );
    });
  }

  bool get _canOwnerRespond =>
      _isStudent &&
      widget.user.id == widget.transaction.ownerId &&
      (widget.transaction.status == 'active' ||
          widget.transaction.status == 'overdue') &&
      !_isReturnClosed;

  bool get _canBorrowerWithdraw =>
      _isStudent &&
      widget.user.id == widget.transaction.borrowerId &&
      !_isReturnClosed;

  bool _canBorrowerReport(
    RentalExtensionDetails extension,
    List<RentalPayment> payments,
  ) {
    final status = widget.transaction.status;
    return _isStudent &&
        widget.user.id == widget.transaction.borrowerId &&
        (status == 'active' || status == 'overdue') &&
        !_isReturnClosed &&
        extension.status == 'accepted' &&
        !payments.any(
          (payment) =>
              payment.paymentStatus == 'reported' ||
              payment.paymentStatus == 'confirmed',
        );
  }

  bool _canOwnerReview(
    RentalExtensionDetails extension,
    RentalPayment payment,
  ) {
    final status = widget.transaction.status;
    return _canOwnerRespond &&
        (status == 'active' || status == 'overdue') &&
        extension.status == 'accepted' &&
        payment.paymentStatus == 'reported';
  }

  @override
  Widget build(BuildContext context) {
    final transaction = widget.transaction;
    return Card(
      elevation: 3,
      color: Colors.white.withValues(alpha: 0.96),
      surfaceTintColor: Colors.transparent,
      shadowColor: PinjaminColors.deepInk.withValues(alpha: 0.12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: Padding(
        padding: const EdgeInsets.all(19),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Rental Extension',
              key: const Key('rentalExtension.title'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            if (_isLoading)
              const Padding(
                padding: EdgeInsets.all(18),
                child: Center(
                  child: CircularProgressIndicator(
                    key: Key('rentalExtension.loading'),
                    color: PinjaminColors.deepInk,
                  ),
                ),
              )
            else if (_loadError != null)
              _loadErrorWidget()
            else ...[
              if (_extensions.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: Text(
                    'Belum ada riwayat extension.',
                    key: Key('rentalExtension.empty'),
                  ),
                ),
              for (final extension in _extensions)
                _extensionCard(context, extension),
              if (_canBorrowerPropose) _proposalForm(context, transaction),
            ],
            if (_actionError != null) ...[
              const SizedBox(height: 12),
              Text(
                _actionError!,
                key: const Key('rentalExtension.actionError'),
                style: const TextStyle(color: Color(0xFFB3261E)),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _loadErrorWidget() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        _loadError!,
        key: const Key('rentalExtension.error'),
        style: Theme.of(context).textTheme.bodyMedium,
      ),
      TextButton.icon(
        key: const Key('rentalExtension.retry'),
        onPressed: _isActing ? null : _loadData,
        icon: const Icon(Icons.refresh_rounded),
        label: const Text('Coba muat ulang'),
      ),
    ],
  );

  Widget _extensionCard(
    BuildContext context,
    RentalExtensionDetails extension,
  ) {
    final payments = _payments
        .where((payment) => payment.extensionId == extension.id)
        .toList(growable: false);
    final responseName = extension.respondedBy == null
        ? null
        : extension.respondedBy == widget.transaction.ownerId
        ? widget.transaction.owner?.name
        : extension.respondedBy == widget.transaction.borrowerId
        ? widget.transaction.borrower?.name
        : null;
    final proposerName = extension.proposerId == widget.transaction.borrowerId
        ? widget.transaction.borrower?.name
        : null;

    return Container(
      key: Key('rentalExtension.item.${extension.id}'),
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: PinjaminColors.softLavenderWhite.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _extensionStatusLabel(extension.status),
            style: const TextStyle(
              color: PinjaminColors.deepInk,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text('Diajukan oleh: ${proposerName ?? 'Peminjam'}'),
          Text(
            'Jatuh tempo usulan: '
            '${_formatExtensionDateTime(context, extension.proposedDueAt)}',
          ),
          Text('Biaya usulan: ${formatDailyPrice(extension.proposedFee)}'),
          if (extension.respondedAt case final respondedAt?)
            Text(
              'Respons ${responseName ?? 'pihak terkait'}: '
              '${_formatExtensionDateTime(context, respondedAt)}',
            )
          else
            const Text('Belum ada respons'),
          if (_canOwnerRespond && extension.status == 'pending')
            _extensionResponseActions(extension),
          if (_canBorrowerWithdraw && extension.status == 'pending')
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                key: Key('rentalExtension.withdraw.${extension.id}'),
                onPressed: _isActing
                    ? null
                    : () => _runAction(
                        'withdraw-${extension.id}',
                        () => widget.authService.withdrawRentalExtension(
                          transactionId: widget.transaction.id,
                          extensionId: extension.id,
                        ),
                      ),
                child: Text(
                  _activeAction == 'withdraw-${extension.id}'
                      ? 'Memproses...'
                      : 'Tarik pengajuan',
                ),
              ),
            ),
          for (final payment in payments) ...[
            _paymentCard(context, payment),
            if (_canOwnerReview(extension, payment))
              _paymentReviewActions(extension, payment),
          ],
          if (_canBorrowerReport(extension, payments))
            _paymentReportForm(extension),
        ],
      ),
    );
  }

  Widget _extensionResponseActions(RentalExtensionDetails extension) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Row(
      children: [
        Expanded(
          child: FilledButton(
            key: Key('rentalExtension.accept.${extension.id}'),
            onPressed: _isActing
                ? null
                : () => _runAction(
                    'accept-${extension.id}',
                    () => widget.authService.acceptRentalExtension(
                      transactionId: widget.transaction.id,
                      extensionId: extension.id,
                    ),
                  ),
            style: FilledButton.styleFrom(
              backgroundColor: PinjaminColors.deepInk,
              foregroundColor: Colors.white,
            ),
            child: Text(
              _activeAction == 'accept-${extension.id}'
                  ? 'Memproses...'
                  : 'Setujui',
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: OutlinedButton(
            key: Key('rentalExtension.reject.${extension.id}'),
            onPressed: _isActing
                ? null
                : () => _runAction(
                    'reject-${extension.id}',
                    () => widget.authService.rejectRentalExtension(
                      transactionId: widget.transaction.id,
                      extensionId: extension.id,
                    ),
                  ),
            child: Text(
              _activeAction == 'reject-${extension.id}'
                  ? 'Memproses...'
                  : 'Tolak',
            ),
          ),
        ),
      ],
    ),
  );

  Widget _paymentCard(BuildContext context, RentalPayment payment) {
    return Container(
      key: Key('rentalExtension.payment.${payment.id}'),
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: PinjaminColors.powderBlue.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _paymentStatusLabel(payment.paymentStatus),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          Text('Nominal: ${formatDailyPrice(payment.amount)}'),
          Text('Metode: ${_paymentMethodLabel(payment.paymentMethod)}'),
          if (payment.paymentNote case final note? when note.isNotEmpty)
            Text('Catatan: $note'),
          if (payment.rejectionNote case final note? when note.isNotEmpty)
            Text('Catatan penolakan: $note'),
          if (payment.reportedAt case final reportedAt?)
            Text(
              'Dilaporkan: ${_formatExtensionDateTime(context, reportedAt)}',
            ),
          if (payment.confirmedAt case final confirmedAt?)
            Text(
              'Dikonfirmasi: ${_formatExtensionDateTime(context, confirmedAt)}',
            ),
          if (payment.rejectedAt case final rejectedAt?)
            Text('Ditolak: ${_formatExtensionDateTime(context, rejectedAt)}'),
          if (payment.hasProof && payment.proofUrl != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: Key('rentalExtension.payment.${payment.id}.proof'),
                onPressed: _proofLoadingPaymentId == payment.id
                    ? null
                    : () => _viewPaymentProof(payment),
                icon: _proofLoadingPaymentId == payment.id
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.receipt_long_rounded),
                label: const Text('Lihat bukti'),
              ),
            ),
        ],
      ),
    );
  }

  Widget _paymentReportForm(RentalExtensionDetails extension) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        key: Key('rentalExtension.payment.reportForm.${extension.id}'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Laporkan pembayaran extension',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            key: Key('rentalExtension.payment.method.${extension.id}'),
            initialValue: _paymentMethod,
            decoration: const InputDecoration(labelText: 'Metode pembayaran'),
            items: const [
              DropdownMenuItem(value: 'cash', child: Text('Tunai')),
              DropdownMenuItem(
                value: 'bank_transfer',
                child: Text('Transfer bank'),
              ),
              DropdownMenuItem(
                value: 'other_manual',
                child: Text('Metode manual lainnya'),
              ),
            ],
            onChanged: _isActing
                ? null
                : (value) => setState(() => _paymentMethod = value ?? 'cash'),
          ),
          TextField(
            key: Key('rentalExtension.payment.note.${extension.id}'),
            controller: _paymentNoteController,
            enabled: !_isActing,
            decoration: const InputDecoration(labelText: 'Catatan (opsional)'),
          ),
          OutlinedButton.icon(
            key: Key('rentalExtension.payment.pickProof.${extension.id}'),
            onPressed: _isActing ? null : _choosePaymentProof,
            icon: const Icon(Icons.attach_file_rounded),
            label: Text(
              _selectedProof == null
                  ? 'Pilih bukti${_paymentMethod == 'cash' ? ' opsional' : ' wajib'}'
                  : _selectedProof!.name,
            ),
          ),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              key: Key('rentalExtension.payment.report.${extension.id}'),
              onPressed: _canSubmitPayment
                  ? () => _reportPayment(extension)
                  : null,
              style: FilledButton.styleFrom(
                backgroundColor: PinjaminColors.deepInk,
                foregroundColor: Colors.white,
              ),
              child: Text(
                _activeAction == 'report-${extension.id}'
                    ? 'Mengirim...'
                    : 'Kirim laporan pembayaran',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _paymentReviewActions(
    RentalExtensionDetails extension,
    RentalPayment payment,
  ) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            key: Key('rentalExtension.payment.rejectionNote.${payment.id}'),
            controller: _rejectionNoteController,
            enabled: !_isActing,
            decoration: const InputDecoration(
              labelText: 'Catatan penolakan (opsional)',
            ),
          ),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  key: Key('rentalExtension.payment.confirm.${payment.id}'),
                  onPressed: _isActing
                      ? null
                      : () => _runAction(
                          'confirm-payment-${payment.id}',
                          () =>
                              widget.authService.confirmRentalExtensionPayment(
                                transactionId: widget.transaction.id,
                                extensionId: extension.id,
                                paymentId: payment.id,
                              ),
                        ),
                  style: FilledButton.styleFrom(
                    backgroundColor: PinjaminColors.deepInk,
                    foregroundColor: Colors.white,
                  ),
                  child: Text(
                    _activeAction == 'confirm-payment-${payment.id}'
                        ? 'Memproses...'
                        : 'Konfirmasi pembayaran',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  key: Key('rentalExtension.payment.reject.${payment.id}'),
                  onPressed: _isActing
                      ? null
                      : () => _runAction(
                          'reject-payment-${payment.id}',
                          () => widget.authService.rejectRentalExtensionPayment(
                            transactionId: widget.transaction.id,
                            extensionId: extension.id,
                            paymentId: payment.id,
                            rejectionNote: _rejectionNoteController.text,
                          ),
                        ),
                  child: Text(
                    _activeAction == 'reject-payment-${payment.id}'
                        ? 'Memproses...'
                        : 'Tolak pembayaran',
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _proposalForm(
    BuildContext context,
    RentalTransactionDetails transaction,
  ) {
    final proposedDueAt = _selectedProposedDueAt;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        key: const Key('rentalExtension.proposalForm'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Ajukan perpanjangan',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          OutlinedButton.icon(
            key: const Key('rentalExtension.chooseDueAt'),
            onPressed: _isActing ? null : _chooseProposedDueAt,
            icon: const Icon(Icons.calendar_month_rounded),
            label: Text(
              proposedDueAt == null
                  ? 'Pilih jatuh tempo baru'
                  : _formatExtensionDateTime(context, proposedDueAt),
            ),
          ),
          Text(
            'Jatuh tempo saat ini: '
            '${_formatExtensionDateTime(context, transaction.dueAt)}',
          ),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              key: const Key('rentalExtension.submit'),
              onPressed: _isActing || proposedDueAt == null
                  ? null
                  : _submitExtension,
              style: FilledButton.styleFrom(
                backgroundColor: PinjaminColors.deepInk,
                foregroundColor: Colors.white,
              ),
              child: Text(
                _activeAction == 'submit'
                    ? 'Mengirim...'
                    : 'Kirim pengajuan extension',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String _extensionStatusLabel(String status) => switch (status) {
  'pending' => 'Menunggu respons pemilik',
  'accepted' => 'Disetujui pemilik',
  'rejected' => 'Ditolak pemilik',
  'withdrawn' => 'Pengajuan ditarik',
  _ => status,
};

String _paymentStatusLabel(String status) => switch (status) {
  'reported' => 'Menunggu konfirmasi pembayaran',
  'confirmed' => 'Pembayaran dikonfirmasi',
  'rejected' => 'Pembayaran ditolak',
  _ => status,
};

String _paymentMethodLabel(String method) => switch (method) {
  'cash' => 'Tunai',
  'bank_transfer' => 'Transfer bank',
  'other_manual' => 'Metode manual lainnya',
  _ => method,
};

String _formatExtensionDateTime(BuildContext context, DateTime value) {
  final local = value.toLocal();
  final localizations = MaterialLocalizations.of(context);
  return '${localizations.formatMediumDate(local)}, '
      '${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(local))}';
}
