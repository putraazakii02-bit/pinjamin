import 'package:material_ui/material_ui.dart';

import '../auth/auth_service.dart';
import '../theme/pinjamin_colors.dart';
import '../widgets/pinjamin_background.dart';

class MyItemsScreen extends StatefulWidget {
  const MyItemsScreen({
    super.key,
    required this.user,
    required this.authService,
    required this.onBack,
  });

  final AuthenticatedUser user;
  final AuthService authService;
  final VoidCallback onBack;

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
                child: isEditing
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
            tooltip: isEditing ? 'Kembali ke daftar barang' : 'Kembali',
            onPressed: isEditing ? _closeForm : widget.onBack,
            icon: const Icon(Icons.arrow_back_rounded),
            color: PinjaminColors.deepInk,
          ),
          Expanded(
            child: Text(
              isEditing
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
          if (!isEditing && widget.user.role == 'student')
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
                              '${item.listingStatus} · Rp ${item.dailyPrice} / hari',
                              key: Key('myItems.item.${item.id}.status'),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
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
