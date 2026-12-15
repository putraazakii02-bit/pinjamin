import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../auth/auth_service.dart';
import '../formatters/daily_price_formatter.dart';
import '../theme/pinjamin_colors.dart';
import '../widgets/pinjamin_background.dart';

class MyItemsScreen extends StatefulWidget {
  const MyItemsScreen({
    super.key,
    required this.user,
    required this.authService,
    required this.onBack,
    this.pickItemImages,
  });

  final AuthenticatedUser user;
  final AuthService authService;
  final VoidCallback onBack;
  final Future<List<PaymentProofFile>?> Function()? pickItemImages;

  @override
  State<MyItemsScreen> createState() => _MyItemsScreenState();
}

class _MyItemsScreenState extends State<MyItemsScreen> {
  List<CatalogItem> _items = const [];
  String? _errorMessage;
  String? _actionMessage;
  bool _isLoading = true;
  bool _isSaving = false;
  String? _deletingItemId;
  CatalogItem? _editingItem;
  Future<List<ItemCategory>>? _categoriesFuture;
  String? _managingPhotosItemId;

  @override
  void initState() {
    super.initState();
    if (widget.user.role == 'student') {
      _loadItems();
    } else {
      _isLoading = false;
      _errorMessage = 'Pengelolaan barang hanya tersedia untuk mahasiswa.';
    }
  }

  Future<void> _loadItems() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final items = await widget.authService.loadMyItems();
      if (!mounted) return;
      setState(() {
        _items = items;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = _userFacingError(error);
        _isLoading = false;
      });
    }
  }

  void _openForm([CatalogItem? item]) {
    if (widget.user.role != 'student') return;
    setState(() {
      _editingItem = item;
      _categoriesFuture = widget.authService.loadItemCategories();
      _actionMessage = null;
    });
  }

  void _closeForm() {
    setState(() {
      _editingItem = null;
      _categoriesFuture = null;
      _isSaving = false;
    });
  }

  void _openPhotoManagement(CatalogItem item) {
    if (widget.user.role != 'student' || widget.user.id != item.ownerId) return;
    setState(() {
      _managingPhotosItemId = item.id;
      _actionMessage = null;
      _errorMessage = null;
    });
  }

  void _closePhotoManagement() {
    setState(() {
      _managingPhotosItemId = null;
    });
  }

  Future<void> _saveItem(_ItemFormData data) async {
    setState(() => _isSaving = true);
    try {
      final item = _editingItem;
      if (item == null) {
        await widget.authService.createItem(
          categoryId: data.categoryId!,
          title: data.title,
          description: data.description,
          dailyPrice: data.dailyPrice,
          itemCondition: data.itemCondition,
          conditionNotes: data.conditionNotes,
        );
      } else {
        await widget.authService.updateItem(
          itemId: item.id,
          categoryId: data.categoryId,
          title: data.title,
          description: data.description,
          dailyPrice: data.dailyPrice,
          itemCondition: data.itemCondition,
          conditionNotes: data.conditionNotes,
          listingStatus: data.listingStatus!,
        );
      }

      if (!mounted) return;
      setState(() {
        _editingItem = null;
        _categoriesFuture = null;
        _isSaving = false;
        _actionMessage = item == null
            ? 'Barang berhasil ditambahkan.'
            : 'Perubahan barang berhasil disimpan.';
        _errorMessage = null;
      });
      await _loadItems();
    } catch (error) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      rethrow;
    }
  }

  Future<void> _confirmDelete(CatalogItem item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus barang?'),
        content: Text('Barang "${item.title}" akan dihapus dari daftar Anda.'),
        actions: [
          TextButton(
            key: const Key('myItems.delete.cancel'),
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            key: const Key('myItems.delete.confirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _deletingItemId = item.id;
      _actionMessage = null;
      _errorMessage = null;
    });
    try {
      await widget.authService.deleteItem(item.id);
      if (!mounted) return;
      setState(() {
        _items = _items.where((current) => current.id != item.id).toList();
        _deletingItemId = null;
        _actionMessage = 'Barang berhasil dihapus.';
      });
      await _loadItems();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _deletingItemId = null;
        _errorMessage = _userFacingError(error);
      });
    }
  }

  Future<List<PaymentProofFile>?> _pickItemImages() async {
    if (widget.pickItemImages != null) {
      return widget.pickItemImages!();
    }

    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp'],
    );
    if (files.isEmpty) return null;

    final selected = <PaymentProofFile>[];
    for (final file in files) {
      final extension = file.name.split('.').last.toLowerCase();
      if (!const {'jpg', 'jpeg', 'png', 'webp'}.contains(extension)) {
        throw const AuthFailure('Format foto harus JPG, JPEG, PNG, atau WebP.');
      }
      final length = await file.length();
      if (length == null) {
        throw const AuthFailure('Ukuran foto tidak dapat dibaca.');
      }
      if (length > 5 * 1024 * 1024) {
        throw const AuthFailure('Ukuran setiap foto maksimal 5 MB.');
      }
      selected.add(
        PaymentProofFile(name: file.name, bytes: await file.readAsBytes()),
      );
    }
    return selected;
  }

  bool get _isManagingPhotos => _managingPhotosItemId != null;

  String _userFacingError(Object error) {
    if (error is AuthFailure) return error.message;
    return 'Terjadi kendala. Silakan coba lagi.';
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = _categoriesFuture != null;
    return Scaffold(
      body: PinjaminBackground(
        child: SafeArea(
          child: Column(
            children: [
              _buildHeader(context, isEditing),
              Expanded(
                child: _isManagingPhotos
                    ? _ItemPhotoManagement(
                        key: ValueKey('photos.$_managingPhotosItemId'),
                        itemId: _managingPhotosItemId!,
                        authService: widget.authService,
                        authenticatedUserId: widget.user.id,
                        canManage:
                            widget.user.role == 'student' &&
                            _items.any(
                              (item) =>
                                  item.id == _managingPhotosItemId &&
                                  item.ownerId == widget.user.id,
                            ),
                        onPickImages: _pickItemImages,
                      )
                    : isEditing
                    ? _ItemManagementForm(
                        key: ValueKey(_editingItem?.id ?? 'new'),
                        item: _editingItem,
                        categoriesFuture: _categoriesFuture!,
                        isSaving: _isSaving,
                        onCancel: _closeForm,
                        onRetryCategories: () => setState(
                          () => _categoriesFuture = widget.authService
                              .loadItemCategories(),
                        ),
                        onSubmit: _saveItem,
                      )
                    : _buildItems(context),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, bool isEditing) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 18, 8),
      child: Row(
        children: [
          IconButton(
            key: const Key('myItems.back'),
            tooltip: isEditing || _isManagingPhotos
                ? 'Kembali ke daftar barang'
                : 'Kembali',
            onPressed: isEditing
                ? _closeForm
                : _isManagingPhotos
                ? _closePhotoManagement
                : widget.onBack,
            icon: const Icon(Icons.arrow_back_rounded),
            color: PinjaminColors.deepInk,
          ),
          Expanded(
            child: Text(
              _isManagingPhotos
                  ? 'Kelola foto'
                  : isEditing
                  ? _editingItem == null
                        ? 'Tambah barang'
                        : 'Edit barang'
                  : 'Barang Saya',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: PinjaminColors.deepInk,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          if (!isEditing && !_isManagingPhotos && widget.user.role == 'student')
            FilledButton.icon(
              key: const Key('myItems.add'),
              onPressed: () => _openForm(),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Tambah'),
              style: FilledButton.styleFrom(
                backgroundColor: PinjaminColors.deepInk,
                foregroundColor: Colors.white,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildItems(BuildContext context) {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(
          color: PinjaminColors.deepInk,
          semanticsLabel: 'Memuat barang milik Anda',
        ),
      );
    }
    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _errorMessage!,
                key: const Key('myItems.error'),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                key: const Key('myItems.retry'),
                onPressed: _loadItems,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Coba lagi'),
              ),
            ],
          ),
        ),
      );
    }
    return Column(
      children: [
        if (_actionMessage != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 0),
            child: Text(
              _actionMessage!,
              key: const Key('myItems.actionResult'),
              style: const TextStyle(color: PinjaminColors.deepInk),
            ),
          ),
        Expanded(
          child: _items.isEmpty
              ? Center(
                  child: Text(
                    'Anda belum memiliki barang.',
                    key: const Key('myItems.empty'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
                  itemCount: _items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final item = _items[index];
                    final isDeleting = _deletingItemId == item.id;
                    return Card(
                      color: Colors.white.withValues(alpha: 0.96),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.title,
                              key: Key('myItems.item.${item.id}.title'),
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(
                                    color: PinjaminColors.deepInk,
                                    fontWeight: FontWeight.w800,
                                  ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              '${item.listingStatus} · ${formatDailyPrice(item.dailyPrice)} / hari',
                              key: Key('myItems.item.${item.id}.status'),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 4,
                              children: [
                                if (widget.user.role == 'student' &&
                                    widget.user.id == item.ownerId)
                                  TextButton.icon(
                                    key: Key('myItems.item.${item.id}.photos'),
                                    onPressed: isDeleting
                                        ? null
                                        : () => _openPhotoManagement(item),
                                    icon: const Icon(
                                      Icons.photo_library_outlined,
                                    ),
                                    label: const Text('Kelola foto'),
                                  ),
                                TextButton.icon(
                                  key: Key('myItems.item.${item.id}.edit'),
                                  onPressed: isDeleting
                                      ? null
                                      : () => _openForm(item),
                                  icon: const Icon(Icons.edit_outlined),
                                  label: const Text('Edit'),
                                ),
                                TextButton.icon(
                                  key: Key('myItems.item.${item.id}.delete'),
                                  onPressed: isDeleting
                                      ? null
                                      : () => _confirmDelete(item),
                                  icon: isDeleting
                                      ? const SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Icon(
                                          Icons.delete_outline_rounded,
                                        ),
                                  label: const Text('Hapus'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _ItemFormData {
  const _ItemFormData({
    required this.categoryId,
    required this.title,
    required this.description,
    required this.dailyPrice,
    required this.itemCondition,
    required this.conditionNotes,
    required this.listingStatus,
  });

  final String? categoryId;
  final String title;
  final String description;
  final String dailyPrice;
  final String itemCondition;
  final String? conditionNotes;
  final String? listingStatus;
}

class _ItemManagementForm extends StatefulWidget {
  const _ItemManagementForm({
    super.key,
    required this.item,
    required this.categoriesFuture,
    required this.isSaving,
    required this.onCancel,
    required this.onRetryCategories,
    required this.onSubmit,
  });

  final CatalogItem? item;
  final Future<List<ItemCategory>> categoriesFuture;
  final bool isSaving;
  final VoidCallback onCancel;
  final VoidCallback onRetryCategories;
  final Future<void> Function(_ItemFormData data) onSubmit;

  @override
  State<_ItemManagementForm> createState() => _ItemManagementFormState();
}

class _ItemManagementFormState extends State<_ItemManagementForm> {
  static const _conditions = ['new', 'like_new', 'good', 'fair'];
  static const _listingStatuses = ['active', 'inactive', 'archived'];

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _dailyPriceController;
  late final TextEditingController _conditionNotesController;
  String? _categoryId;
  late String _itemCondition;
  late String _listingStatus;
  String? _errorMessage;

  bool get _isEditing => widget.item != null;

  @override
  void initState() {
    super.initState();
    final item = widget.item;
    _titleController = TextEditingController(text: item?.title ?? '');
    _descriptionController = TextEditingController(
      text: item?.description ?? '',
    );
    _dailyPriceController = TextEditingController(text: item?.dailyPrice ?? '');
    _conditionNotesController = TextEditingController(
      text: item?.conditionNotes ?? '',
    );
    _categoryId = item?.categoryId;
    _itemCondition = item?.itemCondition ?? 'good';
    _listingStatus = item?.listingStatus ?? 'active';
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _dailyPriceController.dispose();
    _conditionNotesController.dispose();
    super.dispose();
  }

  String? _validatePrice(String? value) {
    final price = value?.trim() ?? '';
    final parsed = double.tryParse(price);
    if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(price) ||
        parsed == null ||
        parsed <= 0 ||
        parsed > 9999999999.99) {
      return 'Masukkan harga positif dengan maksimal 2 angka desimal.';
    }
    return null;
  }

  Future<void> _submit(List<ItemCategory> categories) async {
    if (widget.isSaving || !_formKey.currentState!.validate()) return;

    final selectedCategoryId = _categoryId;
    if (!_isEditing && selectedCategoryId == null) {
      setState(() => _errorMessage = 'Pilih kategori barang.');
      return;
    }
    if (selectedCategoryId != null &&
        !categories.any((category) => category.id == selectedCategoryId)) {
      setState(() => _categoryId = null);
    }

    setState(() => _errorMessage = null);
    try {
      await widget.onSubmit(
        _ItemFormData(
          categoryId:
              selectedCategoryId != null &&
                  categories.any(
                    (category) => category.id == selectedCategoryId,
                  )
              ? selectedCategoryId
              : null,
          title: _titleController.text.trim(),
          description: _descriptionController.text.trim(),
          dailyPrice: _dailyPriceController.text.trim(),
          itemCondition: _itemCondition,
          conditionNotes: _conditionNotesController.text.trim().isEmpty
              ? null
              : _conditionNotesController.text.trim(),
          listingStatus: _isEditing ? _listingStatus : null,
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = error is AuthFailure
            ? error.message
            : 'Barang belum dapat disimpan. Coba lagi.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<ItemCategory>>(
      future: widget.categoriesFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(
            child: CircularProgressIndicator(
              color: PinjaminColors.deepInk,
              semanticsLabel: 'Memuat kategori barang',
            ),
          );
        }
        if (snapshot.hasError || snapshot.data == null) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Kategori belum dapat dimuat.'),
                const SizedBox(height: 10),
                FilledButton(
                  key: const Key('myItems.form.retryCategories'),
                  onPressed: widget.onRetryCategories,
                  child: const Text('Coba lagi'),
                ),
              ],
            ),
          );
        }

        final categories = snapshot.data!;
        final selectedCategoryId =
            categories.any((category) => category.id == _categoryId)
            ? _categoryId
            : null;

        return Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
            children: [
              DropdownButtonFormField<String>(
                key: const Key('myItems.form.category'),
                initialValue: selectedCategoryId,
                decoration: const InputDecoration(labelText: 'Kategori'),
                items: categories
                    .map(
                      (category) => DropdownMenuItem(
                        value: category.id,
                        child: Text(category.name),
                      ),
                    )
                    .toList(),
                onChanged: widget.isSaving
                    ? null
                    : (value) => setState(() => _categoryId = value),
                validator: (value) {
                  if (!_isEditing && value == null) {
                    return 'Pilih kategori barang.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('myItems.form.title'),
                controller: _titleController,
                maxLength: 150,
                decoration: const InputDecoration(labelText: 'Nama barang'),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Nama barang wajib diisi.';
                  }
                  if (value.trim().length > 150) {
                    return 'Nama barang maksimal 150 karakter.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 10),
              TextFormField(
                key: const Key('myItems.form.description'),
                controller: _descriptionController,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(labelText: 'Deskripsi'),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Deskripsi wajib diisi.'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('myItems.form.dailyPrice'),
                controller: _dailyPriceController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Harga sewa per hari',
                  prefixText: 'Rp ',
                ),
                validator: _validatePrice,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                key: const Key('myItems.form.condition'),
                initialValue: _itemCondition,
                decoration: const InputDecoration(labelText: 'Kondisi barang'),
                items: _conditions
                    .map(
                      (condition) => DropdownMenuItem(
                        value: condition,
                        child: Text(condition.replaceAll('_', ' ')),
                      ),
                    )
                    .toList(),
                onChanged: widget.isSaving
                    ? null
                    : (value) {
                        if (value != null) {
                          setState(() => _itemCondition = value);
                        }
                      },
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('myItems.form.conditionNotes'),
                controller: _conditionNotesController,
                minLines: 1,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Catatan kondisi (opsional)',
                ),
              ),
              if (_isEditing) ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  key: const Key('myItems.form.listingStatus'),
                  initialValue: _listingStatus,
                  decoration: const InputDecoration(
                    labelText: 'Status listing',
                  ),
                  items: _listingStatuses
                      .map(
                        (status) => DropdownMenuItem(
                          value: status,
                          child: Text(status),
                        ),
                      )
                      .toList(),
                  onChanged: widget.isSaving
                      ? null
                      : (value) {
                          if (value != null) {
                            setState(() => _listingStatus = value);
                          }
                        },
                ),
              ],
              if (_errorMessage != null) ...[
                const SizedBox(height: 12),
                Text(
                  _errorMessage!,
                  key: const Key('myItems.form.error'),
                  style: const TextStyle(color: Colors.red),
                ),
              ],
              const SizedBox(height: 18),
              FilledButton(
                key: const Key('myItems.form.submit'),
                onPressed: widget.isSaving ? null : () => _submit(categories),
                style: FilledButton.styleFrom(
                  backgroundColor: PinjaminColors.deepInk,
                  foregroundColor: Colors.white,
                ),
                child: widget.isSaving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : Text(_isEditing ? 'Simpan perubahan' : 'Tambah barang'),
              ),
              TextButton(
                key: const Key('myItems.form.cancel'),
                onPressed: widget.isSaving ? null : widget.onCancel,
                child: const Text('Batal'),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ItemPhotoManagement extends StatefulWidget {
  const _ItemPhotoManagement({
    super.key,
    required this.itemId,
    required this.authService,
    required this.authenticatedUserId,
    required this.canManage,
    required this.onPickImages,
  });

  final String itemId;
  final AuthService authService;
  final String authenticatedUserId;
  final bool canManage;
  final Future<List<PaymentProofFile>?> Function() onPickImages;

  @override
  State<_ItemPhotoManagement> createState() => _ItemPhotoManagementState();
}

class _ItemPhotoManagementState extends State<_ItemPhotoManagement> {
  static const _allowedExtensions = {'jpg', 'jpeg', 'png', 'webp'};
  static const _maxImages = 5;
  static const _maxImageBytes = 5 * 1024 * 1024;

  late Future<CatalogItem> _itemFuture;
  String? _message;
  String? _errorMessage;
  bool _isUploading = false;
  String? _busyImageId;

  @override
  void initState() {
    super.initState();
    _itemFuture = widget.authService.loadItemDetail(widget.itemId);
  }

  Future<void> _refresh(String successMessage) async {
    if (!mounted) return;
    setState(() {
      _itemFuture = widget.authService.loadItemDetail(widget.itemId);
      _message = successMessage;
      _errorMessage = null;
    });
  }

  void _retry() {
    setState(() {
      _itemFuture = widget.authService.loadItemDetail(widget.itemId);
      _errorMessage = null;
    });
  }

  Future<void> _upload(CatalogItem item) async {
    if (!widget.canManage || _isUploading || item.images.length >= _maxImages) {
      return;
    }

    setState(() {
      _isUploading = true;
      _message = null;
      _errorMessage = null;
    });
    try {
      final selectedFiles = await widget.onPickImages();
      if (!mounted || selectedFiles == null || selectedFiles.isEmpty) return;
      if (item.images.length + selectedFiles.length > _maxImages) {
        throw const AuthFailure(
          'Maksimal lima foto dapat disimpan untuk setiap barang.',
        );
      }

      for (final file in selectedFiles) {
        final extension = file.name.split('.').last.toLowerCase();
        if (!_allowedExtensions.contains(extension)) {
          throw const AuthFailure(
            'Format foto harus JPG, JPEG, PNG, atau WebP.',
          );
        }
        if (file.bytes.length > _maxImageBytes) {
          throw const AuthFailure('Ukuran setiap foto maksimal 5 MB.');
        }
      }

      await widget.authService.uploadItemImages(
        itemId: widget.itemId,
        images: selectedFiles,
      );
      await _refresh('Foto berhasil diunggah.');
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = error is AuthFailure
            ? error.message
            : 'Foto belum dapat diunggah. Coba lagi.';
      });
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  Future<void> _setPrimary(CatalogItemImage image) async {
    if (!widget.canManage || _busyImageId != null || image.isPrimary) return;
    setState(() {
      _busyImageId = image.id;
      _message = null;
      _errorMessage = null;
    });
    try {
      await widget.authService.setPrimaryItemImage(
        itemId: widget.itemId,
        imageId: image.id,
      );
      await _refresh('Foto utama berhasil diperbarui.');
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = error is AuthFailure
            ? error.message
            : 'Foto utama belum dapat diperbarui. Coba lagi.';
      });
    } finally {
      if (mounted) setState(() => _busyImageId = null);
    }
  }

  Future<void> _delete(CatalogItemImage image) async {
    if (!widget.canManage || _busyImageId != null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus foto?'),
        content: const Text('Foto ini akan dihapus dari barang.'),
        actions: [
          TextButton(
            key: Key('myItems.photo.${image.id}.delete.cancel'),
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            key: Key('myItems.photo.${image.id}.delete.confirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _busyImageId = image.id;
      _message = null;
      _errorMessage = null;
    });
    try {
      await widget.authService.deleteItemImage(
        itemId: widget.itemId,
        imageId: image.id,
      );
      await _refresh('Foto berhasil dihapus.');
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = error is AuthFailure
            ? error.message
            : 'Foto belum dapat dihapus. Coba lagi.';
      });
    } finally {
      if (mounted) setState(() => _busyImageId = null);
    }
  }

  String? _validateOwner(CatalogItem item) {
    if (!widget.canManage || item.ownerId != widget.authenticatedUserId) {
      return 'Anda tidak dapat mengelola foto barang ini.';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<CatalogItem>(
      future: _itemFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(
            child: CircularProgressIndicator(
              color: PinjaminColors.deepInk,
              semanticsLabel: 'Memuat foto barang',
            ),
          );
        }
        if (snapshot.hasError || snapshot.data == null) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _errorMessage ??
                      (snapshot.error is AuthFailure
                          ? (snapshot.error! as AuthFailure).message
                          : 'Foto barang belum dapat dimuat.'),
                  key: const Key('myItems.photos.error'),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 10),
                FilledButton(
                  key: const Key('myItems.photos.retry'),
                  onPressed: _retry,
                  child: const Text('Coba lagi'),
                ),
              ],
            ),
          );
        }

        final item = snapshot.data!;
        final ownerError = _validateOwner(item);
        if (ownerError != null) {
          return Center(
            child: Text(ownerError, key: const Key('myItems.photos.forbidden')),
          );
        }
        final atLimit = item.images.length >= _maxImages;

        return ListView(
          key: const Key('myItems.photos.content'),
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
          children: [
            Text(
              item.title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: PinjaminColors.deepInk,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '${item.images.length} dari $_maxImages foto',
              key: const Key('myItems.photos.count'),
            ),
            if (atLimit)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'Batas lima foto sudah tercapai.',
                  key: Key('myItems.photos.limit'),
                ),
              ),
            const SizedBox(height: 12),
            FilledButton.icon(
              key: const Key('myItems.photos.upload'),
              onPressed: atLimit || _isUploading ? null : () => _upload(item),
              icon: _isUploading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.add_photo_alternate_outlined),
              label: Text(_isUploading ? 'Mengunggah...' : 'Tambah foto'),
              style: FilledButton.styleFrom(
                backgroundColor: PinjaminColors.deepInk,
                foregroundColor: Colors.white,
              ),
            ),
            if (_message != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  _message!,
                  key: const Key('myItems.photos.result'),
                  style: const TextStyle(color: PinjaminColors.deepInk),
                ),
              ),
            if (_errorMessage != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  _errorMessage!,
                  key: const Key('myItems.photos.actionError'),
                  style: const TextStyle(color: Colors.red),
                ),
              ),
            if (item.images.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 28),
                child: Text(
                  'Belum ada foto untuk barang ini.',
                  key: Key('myItems.photos.empty'),
                ),
              )
            else
              ...item.images.map(
                (image) => _ManagedItemPhoto(
                  key: ValueKey('managedPhoto.${image.id}'),
                  image: image,
                  authService: widget.authService,
                  isBusy: _busyImageId == image.id,
                  anyActionBusy: _busyImageId != null || _isUploading,
                  onSetPrimary: () => _setPrimary(image),
                  onDelete: () => _delete(image),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _ManagedItemPhoto extends StatefulWidget {
  const _ManagedItemPhoto({
    super.key,
    required this.image,
    required this.authService,
    required this.isBusy,
    required this.anyActionBusy,
    required this.onSetPrimary,
    required this.onDelete,
  });

  final CatalogItemImage image;
  final AuthService authService;
  final bool isBusy;
  final bool anyActionBusy;
  final VoidCallback onSetPrimary;
  final VoidCallback onDelete;

  @override
  State<_ManagedItemPhoto> createState() => _ManagedItemPhotoState();
}

class _ManagedItemPhotoState extends State<_ManagedItemPhoto> {
  late Future<Uint8List> _imageBytes;

  @override
  void initState() {
    super.initState();
    _loadImage();
  }

  @override
  void didUpdateWidget(covariant _ManagedItemPhoto oldWidget) {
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
    return Card(
      color: Colors.white.withValues(alpha: 0.96),
      margin: const EdgeInsets.only(top: 14),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 190,
              child: FutureBuilder<Uint8List>(
                future: _imageBytes,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(
                      child: CircularProgressIndicator(
                        color: PinjaminColors.deepInk,
                      ),
                    );
                  }
                  if (snapshot.hasError || snapshot.data == null) {
                    return Center(
                      child: IconButton(
                        key: Key('myItems.photo.${widget.image.id}.retry'),
                        tooltip: 'Coba muat foto lagi',
                        onPressed: () => setState(_loadImage),
                        icon: const Icon(Icons.refresh_rounded),
                      ),
                    );
                  }
                  return Image.memory(
                    snapshot.data!,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) =>
                        const Center(child: Icon(Icons.broken_image_outlined)),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
            if (widget.image.isPrimary)
              const Text(
                'Foto utama',
                key: Key('myItems.photo.primaryLabel'),
                style: TextStyle(
                  color: PinjaminColors.deepInk,
                  fontWeight: FontWeight.w700,
                ),
              ),
            Wrap(
              spacing: 4,
              children: [
                if (!widget.image.isPrimary)
                  TextButton(
                    key: Key('myItems.photo.${widget.image.id}.primary'),
                    onPressed: widget.anyActionBusy
                        ? null
                        : widget.onSetPrimary,
                    child: const Text('Jadikan utama'),
                  ),
                TextButton.icon(
                  key: Key('myItems.photo.${widget.image.id}.delete'),
                  onPressed: widget.anyActionBusy ? null : widget.onDelete,
                  icon: widget.isBusy
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.delete_outline_rounded),
                  label: const Text('Hapus'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
