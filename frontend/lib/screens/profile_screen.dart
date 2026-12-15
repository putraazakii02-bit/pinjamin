import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../auth/auth_service.dart';
import '../theme/pinjamin_colors.dart';
import '../widgets/camera_book_hero.dart';
import '../widgets/pinjamin_background.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.user,
    required this.authService,
    required this.onBack,
    required this.onLogout,
    required this.onProfilePhotoChanged,
    this.pickProfilePhoto,
  });

  final AuthenticatedUser user;
  final AuthService authService;
  final VoidCallback onBack;
  final Future<void> Function() onLogout;
  final ValueChanged<String?> onProfilePhotoChanged;
  final Future<PaymentProofFile?> Function()? pickProfilePhoto;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Uint8List? _photoBytes;
  String? _photoUrl;
  String? _photoError;
  bool _isPhotoLoading = false;
  bool _isPhotoSaving = false;
  bool _isPhotoOperationInProgress = false;
  bool _photoLoadFailed = false;
  int _photoLoadGeneration = 0;

  bool get _canManagePhoto =>
      widget.user.role == 'student' && widget.user.studentProfile != null;

  @override
  void initState() {
    super.initState();
    final photoUrl = widget.user.studentProfile?['profile_photo_url'];
    if (_canManagePhoto && photoUrl is String && photoUrl.isNotEmpty) {
      _photoUrl = photoUrl;
      _loadProfilePhoto(photoUrl);
    }
  }

  Future<void> _loadProfilePhoto(String photoUrl) async {
    if (!mounted) return;
    final generation = ++_photoLoadGeneration;
    setState(() {
      _isPhotoLoading = true;
      _photoError = null;
      _photoLoadFailed = false;
    });

    try {
      final bytes = await widget.authService.loadProfilePhoto(photoUrl);
      if (!mounted || generation != _photoLoadGeneration) return;
      setState(() => _photoBytes = bytes);
    } catch (error) {
      if (!mounted || generation != _photoLoadGeneration) return;
      setState(() {
        _photoError = _userFacingError(error);
        _photoLoadFailed = true;
      });
    } finally {
      if (mounted && generation == _photoLoadGeneration) {
        setState(() => _isPhotoLoading = false);
      }
    }
  }

  Future<void> _changeProfilePhoto() async {
    if (!mounted || _isPhotoOperationInProgress) return;
    setState(() => _isPhotoOperationInProgress = true);

    try {
      final photo = await _pickProfilePhoto();
      if (!mounted) return;
      if (photo == null) return;

      setState(() {
        _isPhotoSaving = true;
        _photoError = null;
        _photoLoadFailed = false;
      });
      final result = await widget.authService.uploadProfilePhoto(photo);
      final photoUrl = result.photoUrl;
      if (photoUrl == null) {
        throw const AuthFailure('Respons foto profil dari server tidak valid.');
      }
      if (!mounted) return;
      _photoLoadGeneration++;
      widget.onProfilePhotoChanged(photoUrl);
      setState(() {
        _photoUrl = photoUrl;
        _photoBytes = null;
        _isPhotoLoading = false;
        _photoError = null;
        _photoLoadFailed = false;
      });
      await _loadProfilePhoto(photoUrl);
      if (mounted && result.warning != null) {
        setState(() => _photoError = result.warning);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _photoError = _userFacingError(error);
        _photoLoadFailed = false;
      });
    } finally {
      if (mounted) {
        setState(() {
          _isPhotoSaving = false;
          _isPhotoOperationInProgress = false;
        });
      }
    }
  }

  Future<void> _deleteProfilePhoto() async {
    if (!mounted || _isPhotoOperationInProgress) return;
    setState(() {
      _isPhotoOperationInProgress = true;
      _isPhotoSaving = true;
      _photoError = null;
    });

    try {
      final result = await widget.authService.deleteProfilePhoto();
      if (!mounted) return;
      _photoLoadGeneration++;
      widget.onProfilePhotoChanged(null);
      setState(() {
        _photoUrl = null;
        _photoBytes = null;
        _isPhotoLoading = false;
        _photoLoadFailed = false;
        _photoError = result.warning;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _photoError = _userFacingError(error));
    } finally {
      if (mounted) {
        setState(() {
          _isPhotoSaving = false;
          _isPhotoOperationInProgress = false;
        });
      }
    }
  }

  Future<PaymentProofFile?> _pickProfilePhoto() async {
    if (widget.pickProfilePhoto != null) {
      return widget.pickProfilePhoto!();
    }

    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['jpg', 'jpeg', 'png'],
    );
    if (files.isEmpty) return null;

    final file = files.first;
    final extension = file.name.split('.').last.toLowerCase();
    if (!const {'jpg', 'jpeg', 'png'}.contains(extension)) {
      throw const AuthFailure('Format foto harus JPG, JPEG, atau PNG.');
    }
    final length = await file.length();
    if (length == null) {
      throw const AuthFailure('Ukuran foto tidak dapat dibaca.');
    }
    if (length > 5 * 1024 * 1024) {
      throw const AuthFailure('Ukuran foto maksimal 5 MB.');
    }

    return PaymentProofFile(name: file.name, bytes: await file.readAsBytes());
  }

  String _userFacingError(Object error) {
    if (error is AuthFailure) return error.message;
    return 'Foto profil tidak dapat diproses. Coba lagi.';
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    final profile = user.studentProfile;

    return Scaffold(
      body: PinjaminBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 18, 22, 28),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 470),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        key: const Key('profile.back'),
                        onPressed: widget.onBack,
                        icon: const Icon(Icons.arrow_back_rounded),
                        label: const Text('Kembali ke katalog'),
                        style: TextButton.styleFrom(
                          foregroundColor: PinjaminColors.deepInk,
                        ),
                      ),
                    ),
                    const CameraBookHero(height: 150),
                    Text(
                      'Profil berhasil dimuat',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Data ini berasal dari akun Pinjam[in] Anda.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 22),
                    Card(
                      elevation: 3,
                      color: Colors.white.withValues(alpha: 0.95),
                      surfaceTintColor: Colors.transparent,
                      shadowColor: PinjaminColors.deepInk.withValues(
                        alpha: 0.12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(25),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(21),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _ProfileValue(label: 'Nama', value: user.name),
                            _ProfileValue(label: 'Email', value: user.email),
                            _ProfileValue(label: 'ID pengguna', value: user.id),
                            if (profile == null) ...[
                              const Divider(height: 25),
                              Text(
                                'Profil mahasiswa tidak tersedia untuk akun ini.',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ] else ...[
                              const Divider(height: 25),
                              Text(
                                'Profil mahasiswa',
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(
                                      color: PinjaminColors.deepInk,
                                      fontWeight: FontWeight.w700,
                                    ),
                              ),
                              const SizedBox(height: 13),
                              _ProfileValue(
                                label: 'NIM',
                                value: profile['nim'],
                              ),
                              _ProfileValue(
                                label: 'Universitas',
                                value: profile['university_name'],
                              ),
                              _ProfileValue(
                                label: 'Program studi',
                                value: profile['study_program'],
                              ),
                              _ProfileValue(
                                label: 'WhatsApp',
                                value: profile['whatsapp_number'],
                              ),
                              if (_canManagePhoto) ...[
                                const SizedBox(height: 6),
                                _photoManagementSection(context),
                              ],
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    OutlinedButton.icon(
                      key: const Key('profile.logout'),
                      onPressed: _isPhotoOperationInProgress
                          ? null
                          : widget.onLogout,
                      icon: const Icon(Icons.logout_rounded),
                      label: const Text('Keluar'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: PinjaminColors.deepInk,
                        side: BorderSide(
                          color: PinjaminColors.deepInk.withValues(alpha: 0.35),
                        ),
                        minimumSize: const Size.fromHeight(52),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _photoManagementSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Foto profil',
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: PinjaminColors.deepInk.withValues(alpha: 0.62),
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 10),
        Center(
          child: ClipOval(
            child: Container(
              width: 116,
              height: 116,
              color: PinjaminColors.deepInk.withValues(alpha: 0.06),
              alignment: Alignment.center,
              child: _photoBytes == null
                  ? Icon(
                      Icons.person_rounded,
                      size: 54,
                      color: PinjaminColors.deepInk.withValues(alpha: 0.55),
                    )
                  : Image.memory(
                      _photoBytes!,
                      width: 116,
                      height: 116,
                      fit: BoxFit.cover,
                      key: const Key('profile.photo.image'),
                    ),
            ),
          ),
        ),
        if (_isPhotoLoading) ...[
          const SizedBox(height: 10),
          const Center(
            child: SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
        ],
        if (_isPhotoSaving) ...[
          const SizedBox(height: 10),
          const Center(child: Text('Menyimpan foto...')),
        ],
        if (_photoError != null) ...[
          const SizedBox(height: 8),
          Text(
            _photoError!,
            key: const Key('profile.photo.error'),
            style: TextStyle(color: Theme.of(context).colorScheme.error),
            textAlign: TextAlign.center,
          ),
        ],
        if (_photoLoadFailed && _photoUrl != null)
          TextButton(
            key: const Key('profile.photo.retry'),
            onPressed: _isPhotoOperationInProgress || _isPhotoLoading
                ? null
                : () => _loadProfilePhoto(_photoUrl!),
            child: const Text('Coba muat ulang foto'),
          ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          key: const Key('profile.photo.choose'),
          onPressed: _isPhotoOperationInProgress ? null : _changeProfilePhoto,
          icon: const Icon(Icons.photo_camera_outlined),
          label: Text(_photoUrl == null ? 'Unggah foto' : 'Ganti foto'),
          style: OutlinedButton.styleFrom(
            foregroundColor: PinjaminColors.deepInk,
            side: BorderSide(
              color: PinjaminColors.deepInk.withValues(alpha: 0.35),
            ),
            minimumSize: const Size.fromHeight(48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
          ),
        ),
        if (_photoUrl != null) ...[
          const SizedBox(height: 6),
          TextButton.icon(
            key: const Key('profile.photo.delete'),
            onPressed: _isPhotoOperationInProgress ? null : _deleteProfilePhoto,
            icon: const Icon(Icons.delete_outline_rounded),
            label: const Text('Hapus foto'),
            style: TextButton.styleFrom(
              foregroundColor: PinjaminColors.deepInk,
            ),
          ),
        ],
      ],
    );
  }
}

class _ProfileValue extends StatelessWidget {
  const _ProfileValue({required this.label, required this.value});

  final String label;
  final Object? value;

  @override
  Widget build(BuildContext context) {
    final displayValue = value == null || value.toString().isEmpty
        ? 'Belum diatur'
        : value.toString();

    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: PinjaminColors.deepInk.withValues(alpha: 0.62),
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 3),
          SelectableText(
            displayValue,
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
