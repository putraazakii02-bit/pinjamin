import 'package:material_ui/material_ui.dart';

import '../auth/auth_service.dart';
import '../theme/pinjamin_colors.dart';
import '../widgets/pinjamin_background.dart';

class AdminCategoriesScreen extends StatefulWidget {
  const AdminCategoriesScreen({
    super.key,
    required this.user,
    required this.authService,
    required this.onBack,
  });

  final AuthenticatedUser user;
  final AuthService authService;
  final VoidCallback onBack;

  @override
  State<AdminCategoriesScreen> createState() => _AdminCategoriesScreenState();
}

class _AdminCategoriesScreenState extends State<AdminCategoriesScreen> {
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  List<AdminCategory> _categories = const [];
  AdminCategory? _editingCategory;
  bool _isLoading = true;
  bool _isSaving = false;
  String? _activeCategoryId;
  String? _loadError;
  String? _formError;
  String? _actionError;
  String? _actionMessage;

  bool get _isEditing => _editingCategory != null;
  bool get _isShowingForm => _isEditing || _creatingCategory;
  bool _creatingCategory = false;

  @override
  void initState() {
    super.initState();
    if (widget.user.role == 'admin') {
      _loadCategories();
    } else {
      _isLoading = false;
      _loadError = 'Akses pengelolaan kategori hanya untuk admin.';
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _loadCategories() async {
    if (widget.user.role != 'admin') return;
    setState(() {
      _isLoading = true;
      _loadError = null;
    });

    try {
      final categories = await widget.authService.loadAdminCategories();
      if (!mounted) return;
      setState(() {
        _categories = categories;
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

  void _openCreateForm() {
    setState(() {
      _creatingCategory = true;
      _editingCategory = null;
      _nameController.clear();
      _descriptionController.clear();
      _formError = null;
      _actionError = null;
      _actionMessage = null;
    });
  }

  void _openEditForm(AdminCategory category) {
    setState(() {
      _creatingCategory = false;
      _editingCategory = category;
      _nameController.text = category.name;
      _descriptionController.text = category.description ?? '';
      _formError = null;
      _actionError = null;
      _actionMessage = null;
    });
  }

  void _closeForm() {
    setState(() {
      _creatingCategory = false;
      _editingCategory = null;
      _formError = null;
    });
  }

  Future<void> _saveCategory() async {
    if (_isSaving) return;
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _formError = 'Nama kategori wajib diisi.');
      return;
    }
    if (name.length > 80) {
      setState(() => _formError = 'Nama kategori maksimal 80 karakter.');
      return;
    }

    final description = _descriptionController.text.trim();
    setState(() {
      _isSaving = true;
      _formError = null;
      _actionError = null;
    });

    try {
      final editingCategory = _editingCategory;
      if (editingCategory == null) {
        await widget.authService.createAdminCategory(
          name: name,
          description: description.isEmpty ? null : description,
        );
      } else {
        await widget.authService.updateAdminCategory(
          categoryId: editingCategory.id,
          name: name,
          description: description.isEmpty ? null : description,
        );
      }

      if (!mounted) return;
      setState(() {
        _creatingCategory = false;
        _editingCategory = null;
        _isSaving = false;
        _actionMessage = editingCategory == null
            ? 'Kategori berhasil ditambahkan.'
            : 'Kategori berhasil diperbarui.';
        _nameController.clear();
        _descriptionController.clear();
      });
      await _loadCategories();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _formError = _userFacingError(error);
      });
    }
  }

  Future<void> _changeStatus(AdminCategory category, bool isActive) async {
    if (_activeCategoryId != null) return;
    setState(() {
      _activeCategoryId = category.id;
      _actionError = null;
      _actionMessage = null;
    });

    try {
      await widget.authService.updateAdminCategoryStatus(
        categoryId: category.id,
        isActive: isActive,
      );
      if (!mounted) return;
      setState(
        () => _actionMessage = isActive
            ? 'Kategori berhasil diaktifkan.'
            : 'Kategori berhasil dinonaktifkan.',
      );
      await _loadCategories();
    } catch (error) {
      if (!mounted) return;
      setState(() => _actionError = _userFacingError(error));
    } finally {
      if (mounted) setState(() => _activeCategoryId = null);
    }
  }

  String _userFacingError(Object error) {
    if (error is AuthFailure) return error.message;
    return 'Terjadi kendala. Silakan coba lagi.';
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = widget.user.role == 'admin';
    return Scaffold(
      body: PinjaminBackground(
        child: SafeArea(
          child: Column(
            children: [
              _buildHeader(context, isAdmin),
              Expanded(
                child: !isAdmin
                    ? _buildAccessDenied()
                    : _isShowingForm
                    ? _buildForm(context)
                    : _buildCategoryList(context),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, bool isAdmin) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 18, 8),
      child: Row(
        children: [
          IconButton(
            key: const Key('adminCategories.back'),
            onPressed: widget.onBack,
            tooltip: 'Kembali ke katalog',
            icon: const Icon(Icons.arrow_back_rounded),
            color: PinjaminColors.deepInk,
          ),
          Expanded(
            child: Text(
              'Kelola kategori',
              key: const Key('adminCategories.title'),
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: PinjaminColors.deepInk,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          if (isAdmin && !_isShowingForm)
            FilledButton.icon(
              key: const Key('adminCategories.add'),
              onPressed: _isLoading ? null : _openCreateForm,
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

  Widget _buildAccessDenied() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          _loadError ?? 'Akses pengelolaan kategori hanya untuk admin.',
          key: const Key('adminCategories.accessDenied'),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }

  Widget _buildCategoryList(BuildContext context) {
    if (_isLoading) {
      return const Center(
        key: Key('adminCategories.loading'),
        child: CircularProgressIndicator(
          color: PinjaminColors.deepInk,
          semanticsLabel: 'Memuat kategori',
        ),
      );
    }
    if (_loadError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _loadError!,
                key: const Key('adminCategories.error'),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                key: const Key('adminCategories.retry'),
                onPressed: _loadCategories,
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

    return Column(
      children: [
        if (_actionMessage != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 0),
            child: Text(
              _actionMessage!,
              key: const Key('adminCategories.actionResult'),
              style: const TextStyle(color: PinjaminColors.deepInk),
            ),
          ),
        if (_actionError != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 0),
            child: Text(
              _actionError!,
              key: const Key('adminCategories.actionError'),
              style: const TextStyle(color: Color(0xFFB3261E)),
            ),
          ),
        Expanded(
          child: _categories.isEmpty
              ? Center(
                  child: Text(
                    'Belum ada kategori.',
                    key: const Key('adminCategories.empty'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                )
              : ListView.separated(
                  key: const Key('adminCategories.list'),
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
                  itemCount: _categories.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) =>
                      _buildCategoryCard(_categories[index]),
                ),
        ),
      ],
    );
  }

  Widget _buildCategoryCard(AdminCategory category) {
    final isBusy = _activeCategoryId != null;
    return Card(
      key: Key('adminCategories.category.${category.id}'),
      color: Colors.white.withValues(alpha: 0.96),
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    category.name,
                    style: const TextStyle(
                      color: PinjaminColors.deepInk,
                      fontWeight: FontWeight.w800,
                      fontSize: 17,
                    ),
                  ),
                ),
                DecoratedBox(
                  key: Key('adminCategories.category.${category.id}.status'),
                  decoration: BoxDecoration(
                    color: category.isActive
                        ? PinjaminColors.powderBlue.withValues(alpha: 0.35)
                        : PinjaminColors.softLavenderWhite,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    child: Text(category.isActive ? 'Aktif' : 'Nonaktif'),
                  ),
                ),
              ],
            ),
            if (category.description?.isNotEmpty == true) ...[
              const SizedBox(height: 6),
              Text(category.description!),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Switch(
                        key: Key(
                          'adminCategories.category.${category.id}.toggle',
                        ),
                        value: category.isActive,
                        onChanged: isBusy || _isLoading
                            ? null
                            : (value) => _changeStatus(category, value),
                        activeThumbColor: PinjaminColors.deepInk,
                      ),
                      Expanded(
                        child: Text(
                          category.isActive
                              ? 'Nonaktifkan kategori'
                              : 'Aktifkan kategori',
                          style: const TextStyle(color: PinjaminColors.deepInk),
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton.icon(
                  key: Key('adminCategories.category.${category.id}.edit'),
                  onPressed: isBusy ? null : () => _openEditForm(category),
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Edit'),
                  style: TextButton.styleFrom(
                    foregroundColor: PinjaminColors.deepInk,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildForm(BuildContext context) {
    final isNewCategory = _creatingCategory;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
      child: Card(
        color: Colors.white.withValues(alpha: 0.96),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                isNewCategory ? 'Tambah kategori' : 'Edit kategori',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: PinjaminColors.deepInk,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                key: const Key('adminCategories.form.name'),
                controller: _nameController,
                enabled: !_isSaving,
                maxLength: 80,
                decoration: const InputDecoration(
                  labelText: 'Nama kategori',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                key: const Key('adminCategories.form.description'),
                controller: _descriptionController,
                enabled: !_isSaving,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Deskripsi (opsional)',
                  border: OutlineInputBorder(),
                ),
              ),
              if (_formError != null) ...[
                const SizedBox(height: 10),
                Text(
                  _formError!,
                  key: const Key('adminCategories.form.error'),
                  style: const TextStyle(color: Color(0xFFB3261E)),
                ),
              ],
              const SizedBox(height: 14),
              FilledButton(
                key: const Key('adminCategories.form.submit'),
                onPressed: _isSaving ? null : _saveCategory,
                style: FilledButton.styleFrom(
                  backgroundColor: PinjaminColors.deepInk,
                  foregroundColor: Colors.white,
                ),
                child: Text(
                  _isSaving
                      ? 'Menyimpan...'
                      : isNewCategory
                      ? 'Simpan kategori'
                      : 'Simpan perubahan',
                ),
              ),
              TextButton(
                key: const Key('adminCategories.form.cancel'),
                onPressed: _isSaving ? null : _closeForm,
                child: const Text('Batal'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
