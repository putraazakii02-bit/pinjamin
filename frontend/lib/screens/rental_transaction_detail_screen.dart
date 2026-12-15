import 'package:material_ui/material_ui.dart';
import 'package:file_picker/file_picker.dart';
import 'package:pdfx/pdfx.dart';

import '../auth/auth_service.dart';
import '../formatters/daily_price_formatter.dart';
import '../theme/pinjamin_colors.dart';
import '../widgets/pinjamin_background.dart';
import 'rental_extension_section.dart';
import 'rental_transactions_screen.dart' show transactionStatusLabel;

class RentalTransactionDetailScreen extends StatefulWidget {
  const RentalTransactionDetailScreen({
    super.key,
    required this.transactionId,
    required this.user,
    required this.authService,
    required this.onBack,
    this.pickPaymentProof,
  });

  final String transactionId;
  final AuthenticatedUser user;
  final AuthService authService;
  final VoidCallback onBack;
  final Future<PaymentProofFile?> Function()? pickPaymentProof;

  @override
  State<RentalTransactionDetailScreen> createState() =>
      _RentalTransactionDetailScreenState();
}

class _RentalTransactionDetailScreenState
    extends State<RentalTransactionDetailScreen> {
  RentalTransactionDetails? _transaction;
  List<RentalPayment> _payments = const [];
  String? _errorMessage;
  String? _paymentError;
  String? _actionError;
  String? _transactionActionError;
  String? _activeTransactionAction;
  bool _isLoading = true;
  bool _isPaymentsLoading = true;
  bool _isActing = false;
  String? _proofLoadingPaymentId;
  String _paymentMethod = 'cash';
  PaymentProofFile? _selectedProof;
  final TextEditingController _paymentNoteController = TextEditingController();
  final TextEditingController _rejectionNoteController =
      TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadTransaction();
    _loadPayments();
  }

  @override
  void dispose() {
    _paymentNoteController.dispose();
    _rejectionNoteController.dispose();
    super.dispose();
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

  Future<void> _loadPayments() async {
    setState(() {
      _isPaymentsLoading = true;
      _paymentError = null;
    });

    try {
      final payments = await widget.authService.loadRentalFeePayments(
        widget.transactionId,
      );
      if (!mounted) return;
      setState(() {
        _payments = payments;
        _isPaymentsLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isPaymentsLoading = false;
        _paymentError = error is AuthFailure
            ? error.message
            : 'Riwayat pembayaran belum dapat dimuat. Coba lagi.';
      });
    }
  }

  Future<void> _refreshAfterExtensionMutation() async {
    await Future.wait([_loadTransaction(), _loadPayments()]);
  }

  Future<PaymentProofFile?> _pickProof() async {
    if (widget.pickPaymentProof != null) {
      return widget.pickPaymentProof!();
    }
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['jpg', 'jpeg', 'png', 'pdf'],
    );
    if (file == null) return null;
    final length = await file.length();
    if (length == null) {
      throw const AuthFailure('Ukuran file bukti tidak dapat dibaca.');
    }
    if (length > 5 * 1024 * 1024) {
      throw const AuthFailure('Ukuran bukti maksimal 5 MB.');
    }
    return PaymentProofFile(name: file.name, bytes: await file.readAsBytes());
  }

  Future<void> _chooseProof() async {
    try {
      final proof = await _pickProof();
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

  Future<void> _runPaymentAction(Future<void> Function() action) async {
    setState(() {
      _isActing = true;
      _actionError = null;
    });
    try {
      await action();
      if (!mounted) return;
      await Future.wait([_loadTransaction(), _loadPayments()]);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _actionError = error is AuthFailure
            ? error.message
            : 'Pembayaran belum dapat diproses. Coba lagi.';
      });
    } finally {
      if (mounted) setState(() => _isActing = false);
    }
  }

  Future<void> _runTransactionAction(
    String actionKey,
    Future<void> Function() action,
  ) async {
    if (_isActing) return;

    setState(() {
      _isActing = true;
      _activeTransactionAction = actionKey;
      _transactionActionError = null;
    });

    try {
      await action();
      if (!mounted) return;
      await _loadTransaction();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _transactionActionError = error is AuthFailure
            ? error.message
            : 'Tindakan transaksi belum dapat diproses. Coba lagi.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isActing = false;
          _activeTransactionAction = null;
        });
      }
    }
  }

  Future<void> _reportPayment() async {
    await _runPaymentAction(
      () => widget.authService.reportRentalFeePayment(
        transactionId: widget.transactionId,
        paymentMethod: _paymentMethod,
        paymentNote: _paymentNoteController.text,
        proof: _selectedProof,
      ),
    );
    if (_actionError == null && mounted) {
      setState(() {
        _selectedProof = null;
        _paymentNoteController.clear();
      });
    }
  }

  Future<void> _confirmPayment(String paymentId) {
    return _runPaymentAction(
      () => widget.authService.confirmRentalFeePayment(
        transactionId: widget.transactionId,
        paymentId: paymentId,
      ),
    );
  }

  Future<void> _rejectPayment(String paymentId) {
    return _runPaymentAction(
      () => widget.authService.rejectRentalFeePayment(
        transactionId: widget.transactionId,
        paymentId: paymentId,
        rejectionNote: _rejectionNoteController.text,
      ),
    );
  }

  bool _canBorrowerReport(RentalTransactionDetails transaction) =>
      widget.user.role == 'student' &&
      widget.user.id == transaction.borrowerId &&
      transaction.status == 'awaiting_payment';

  bool _canOwnerReview(RentalTransactionDetails transaction) =>
      widget.user.role == 'student' &&
      widget.user.id == transaction.ownerId &&
      transaction.status == 'awaiting_payment_confirmation';

  Widget? _buildTransactionActions(
    BuildContext context,
    RentalTransactionDetails transaction,
  ) {
    if (widget.user.role == 'student' &&
        widget.user.id == transaction.ownerId &&
        transaction.status == 'awaiting_handover' &&
        transaction.ownerHandoverConfirmedAt == null) {
      return _buildTransactionAction(
        context,
        actionKey: 'owner-handover',
        buttonKey: 'rentalTransactionDetail.handover.ownerConfirm',
        label: 'Konfirmasi penyerahan barang',
        icon: Icons.inventory_2_outlined,
        action: () => widget.authService.confirmOwnerHandover(transaction.id),
      );
    }

    if (widget.user.role == 'student' &&
        widget.user.id == transaction.borrowerId &&
        transaction.status == 'awaiting_handover' &&
        transaction.ownerHandoverConfirmedAt != null &&
        transaction.borrowerReceivedConfirmedAt == null) {
      return _buildTransactionAction(
        context,
        actionKey: 'borrower-receipt',
        buttonKey: 'rentalTransactionDetail.handover.borrowerConfirm',
        label: 'Konfirmasi penerimaan barang',
        icon: Icons.check_circle_outline_rounded,
        action: () => widget.authService.confirmBorrowerReceipt(transaction.id),
      );
    }

    if (widget.user.role == 'student' &&
        widget.user.id == transaction.borrowerId &&
        (transaction.status == 'active' || transaction.status == 'overdue') &&
        transaction.borrowerReturnedAt == null) {
      return _buildTransactionAction(
        context,
        actionKey: 'borrower-return',
        buttonKey: 'rentalTransactionDetail.return.borrowerConfirm',
        label: 'Mulai pengembalian barang',
        icon: Icons.assignment_return_outlined,
        action: () => widget.authService.confirmBorrowerReturn(transaction.id),
      );
    }

    if (widget.user.role == 'student' &&
        widget.user.id == transaction.ownerId &&
        transaction.status == 'return_pending_confirmation' &&
        transaction.borrowerReturnedAt != null &&
        transaction.ownerReturnReceivedAt == null) {
      return _buildTransactionAction(
        context,
        actionKey: 'owner-return',
        buttonKey: 'rentalTransactionDetail.return.ownerConfirm',
        label: 'Konfirmasi penerimaan pengembalian',
        icon: Icons.move_to_inbox_outlined,
        action: () => widget.authService.confirmOwnerReturn(transaction.id),
      );
    }

    return null;
  }

  Widget _buildTransactionAction(
    BuildContext context, {
    required String actionKey,
    required String buttonKey,
    required String label,
    required IconData icon,
    required Future<void> Function() action,
  }) {
    return Card(
      color: Colors.white.withValues(alpha: 0.96),
      elevation: 3,
      surfaceTintColor: Colors.transparent,
      shadowColor: PinjaminColors.deepInk.withValues(alpha: 0.12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_transactionActionError != null) ...[
              Text(
                _transactionActionError!,
                key: const Key('rentalTransactionDetail.actionError'),
                style: const TextStyle(color: Color(0xFFB3261E)),
              ),
              const SizedBox(height: 10),
            ],
            FilledButton.icon(
              key: Key(buttonKey),
              onPressed: _isActing
                  ? null
                  : () => _runTransactionAction(actionKey, action),
              icon: _activeTransactionAction == actionKey
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Icon(icon),
              label: Text(
                _activeTransactionAction == actionKey ? 'Memproses...' : label,
              ),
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

  Future<void> _showPaymentProof(RentalPayment payment) async {
    setState(() {
      _proofLoadingPaymentId = payment.id;
      _paymentError = null;
    });
    try {
      final proof = await widget.authService.loadRentalPaymentProof(
        transactionId: widget.transactionId,
        payment: payment,
      );
      if (!mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) =>
              _PaymentProofScreen(proof: proof, title: 'Bukti pembayaran'),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _paymentError = error is AuthFailure
            ? error.message
            : 'Bukti pembayaran belum dapat dimuat. Coba lagi.';
      });
    } finally {
      if (mounted) setState(() => _proofLoadingPaymentId = null);
    }
  }

  void _previewSelectedProof(PaymentProofFile proof) {
    final extension = proof.name.split('.').last.toLowerCase();
    if (extension != 'pdf') return;
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => _PaymentProofScreen(
          proof: RentalPaymentProof(
            bytes: proof.bytes,
            contentType: 'application/pdf',
          ),
          title: 'Pratinjau bukti',
        ),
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
    final transactionActions = _buildTransactionActions(context, transaction);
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
                    value: formatDailyPrice(transaction.agreedDailyPrice),
                    keyName: 'rentalTransactionDetail.dailyPrice',
                  ),
                  _DetailRow(
                    label: 'Total harga',
                    value: formatDailyPrice(transaction.totalPrice),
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
          if (transactionActions != null) ...[
            const SizedBox(height: 12),
            transactionActions,
          ],
          const SizedBox(height: 12),
          RentalExtensionSection(
            transaction: transaction,
            user: widget.user,
            authService: widget.authService,
            onMutationSuccess: _refreshAfterExtensionMutation,
            pickPaymentProof: _pickProof,
            onViewPaymentProof: _showPaymentProof,
          ),
          const SizedBox(height: 12),
          _buildPaymentSection(context, transaction),
        ],
      ),
    );
  }

  Widget _buildPaymentSection(
    BuildContext context,
    RentalTransactionDetails transaction,
  ) {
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
              'Pembayaran rental',
              key: const Key('rentalTransactionDetail.payments.title'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            if (_isPaymentsLoading)
              const Padding(
                padding: EdgeInsets.all(18),
                child: Center(
                  child: CircularProgressIndicator(
                    key: Key('rentalTransactionDetail.payments.loading'),
                    color: PinjaminColors.deepInk,
                  ),
                ),
              )
            else if (_paymentError != null)
              _paymentLoadError(context)
            else if (_payments.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Text(
                  'Belum ada riwayat pembayaran rental.',
                  key: Key('rentalTransactionDetail.payments.empty'),
                ),
              )
            else
              for (final payment in _payments)
                _paymentHistoryCard(context, transaction, payment),
            if (_canBorrowerReport(transaction)) ...[
              const SizedBox(height: 18),
              _reportPaymentForm(context),
            ],
            if (_canOwnerReview(transaction))
              for (final payment in _payments.where(
                (payment) => payment.paymentStatus == 'reported',
              ))
                _ownerReviewActions(context, payment),
            if (_actionError != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  _actionError!,
                  key: const Key('rentalTransactionDetail.payment.actionError'),
                  style: const TextStyle(color: Color(0xFFB3261E)),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _paymentLoadError(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        _paymentError!,
        key: const Key('rentalTransactionDetail.payments.error'),
        style: Theme.of(context).textTheme.bodyMedium,
      ),
      TextButton.icon(
        key: const Key('rentalTransactionDetail.payments.retry'),
        onPressed: _loadPayments,
        icon: const Icon(Icons.refresh_rounded),
        label: const Text('Coba muat ulang'),
      ),
    ],
  );

  Widget _paymentHistoryCard(
    BuildContext context,
    RentalTransactionDetails transaction,
    RentalPayment payment,
  ) {
    return Container(
      key: Key('rentalTransactionDetail.payment.${payment.id}'),
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: PinjaminColors.powderBlue.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_paymentStatusLabel(payment.paymentStatus)),
          const SizedBox(height: 5),
          Text('Metode: ${_paymentMethodLabel(payment.paymentMethod)}'),
          Text('Nominal: ${formatDailyPrice(payment.amount)}'),
          if (payment.paymentNote case final note? when note.isNotEmpty)
            Text('Catatan: $note'),
          if (payment.rejectionNote case final note? when note.isNotEmpty)
            Text('Catatan penolakan: $note'),
          if (payment.reportedAt case final reportedAt?)
            Text('Dilaporkan: ${_formatDateTime(context, reportedAt)}'),
          if (payment.confirmedAt case final confirmedAt?)
            Text('Dikonfirmasi: ${_formatDateTime(context, confirmedAt)}'),
          if (payment.rejectedAt case final rejectedAt?)
            Text('Ditolak: ${_formatDateTime(context, rejectedAt)}'),
          if (payment.hasProof)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: Key('rentalTransactionDetail.payment.${payment.id}.proof'),
                onPressed: _proofLoadingPaymentId == payment.id
                    ? null
                    : () => _showPaymentProof(payment),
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

  Widget _reportPaymentForm(BuildContext context) {
    final proof = _selectedProof;
    final extension = proof?.name.split('.').last.toLowerCase();
    return Column(
      key: const Key('rentalTransactionDetail.payment.reportForm'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Laporkan pembayaran',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          key: const Key('rentalTransactionDetail.payment.method'),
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
        const SizedBox(height: 10),
        TextField(
          key: const Key('rentalTransactionDetail.payment.note'),
          controller: _paymentNoteController,
          enabled: !_isActing,
          decoration: const InputDecoration(
            labelText: 'Catatan (opsional)',
            alignLabelWithHint: true,
          ),
          minLines: 2,
          maxLines: 4,
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          key: const Key('rentalTransactionDetail.payment.pickProof'),
          onPressed: _isActing ? null : _chooseProof,
          icon: const Icon(Icons.attach_file_rounded),
          label: Text(
            _selectedProof == null
                ? 'Pilih bukti${_paymentMethod == 'cash' ? ' opsional' : ' wajib'} (maks. 5 MB)'
                : 'Ganti bukti',
          ),
        ),
        if (proof != null) ...[
          const SizedBox(height: 8),
          Text(
            proof.name,
            key: const Key('rentalTransactionDetail.payment.fileName'),
          ),
          if (extension == 'jpg' || extension == 'jpeg' || extension == 'png')
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.memory(
                proof.bytes,
                key: const Key('rentalTransactionDetail.payment.imagePreview'),
                height: 150,
                width: double.infinity,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) =>
                    const Text('Pratinjau gambar tidak tersedia.'),
              ),
            )
          else if (extension == 'pdf')
            TextButton.icon(
              key: const Key('rentalTransactionDetail.payment.pdfPreview'),
              onPressed: () => _previewSelectedProof(proof),
              icon: const Icon(Icons.picture_as_pdf_rounded),
              label: const Text('Pratinjau PDF'),
            ),
        ],
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            key: const Key('rentalTransactionDetail.payment.report'),
            onPressed: _isActing ? null : _reportPayment,
            icon: _isActing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.send_rounded),
            label: const Text('Kirim laporan pembayaran'),
            style: FilledButton.styleFrom(
              backgroundColor: PinjaminColors.deepInk,
              foregroundColor: Colors.white,
            ),
          ),
        ),
      ],
    );
  }

  Widget _ownerReviewActions(BuildContext context, RentalPayment payment) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        key: Key('rentalTransactionDetail.payment.review.${payment.id}'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            key: Key(
              'rentalTransactionDetail.payment.rejectionNote.${payment.id}',
            ),
            controller: _rejectionNoteController,
            enabled: !_isActing,
            decoration: const InputDecoration(
              labelText: 'Catatan penolakan (opsional)',
            ),
            minLines: 1,
            maxLines: 3,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  key: Key(
                    'rentalTransactionDetail.payment.confirm.${payment.id}',
                  ),
                  onPressed: _isActing
                      ? null
                      : () => _confirmPayment(payment.id),
                  style: FilledButton.styleFrom(
                    backgroundColor: PinjaminColors.deepInk,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Konfirmasi'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  key: Key(
                    'rentalTransactionDetail.payment.reject.${payment.id}',
                  ),
                  onPressed: _isActing
                      ? null
                      : () => _rejectPayment(payment.id),
                  child: const Text('Tolak'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _paymentStatusLabel(String status) => switch (status) {
    'reported' => 'Menunggu konfirmasi',
    'confirmed' => 'Terkonfirmasi',
    'rejected' => 'Ditolak',
    _ => status,
  };

  String _paymentMethodLabel(String method) => switch (method) {
    'cash' => 'Tunai',
    'bank_transfer' => 'Transfer bank',
    'other_manual' => 'Metode manual lainnya',
    _ => method,
  };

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

class _PaymentProofScreen extends StatefulWidget {
  const _PaymentProofScreen({required this.proof, required this.title});

  final RentalPaymentProof proof;
  final String title;

  @override
  State<_PaymentProofScreen> createState() => _PaymentProofScreenState();
}

class _PaymentProofScreenState extends State<_PaymentProofScreen> {
  PdfControllerPinch? _pdfController;

  @override
  void initState() {
    super.initState();
    if (widget.proof.contentType == 'application/pdf') {
      _pdfController = PdfControllerPinch(
        document: PdfDocument.openData(widget.proof.bytes),
      );
    }
  }

  @override
  void dispose() {
    _pdfController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isPdf = widget.proof.contentType == 'application/pdf';
    final isImage = widget.proof.contentType.startsWith('image/');
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: isPdf
          ? PdfViewPinch(controller: _pdfController!)
          : isImage
          ? Center(
              child: InteractiveViewer(
                child: Image.memory(
                  widget.proof.bytes,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) =>
                      const Text('Bukti gambar tidak dapat ditampilkan.'),
                ),
              ),
            )
          : const Center(child: Text('Format bukti tidak dapat ditampilkan.')),
    );
  }
}

String _formatDateTime(BuildContext context, DateTime value) {
  final local = value.toLocal();
  final localizations = MaterialLocalizations.of(context);
  return '${localizations.formatMediumDate(local)}, '
      '${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(local))}';
}
