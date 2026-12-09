import 'package:material_ui/material_ui.dart';

import '../auth/auth_service.dart';
import '../theme/pinjamin_colors.dart';
import '../widgets/camera_book_hero.dart';
import '../widgets/pinjamin_background.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    required this.onSubmit,
    required this.onRegister,
    required this.isLoading,
    this.errorMessage,
  });

  final Future<void> Function(String email, String password) onSubmit;
  final Future<void> Function(StudentRegistration registration) onRegister;
  final bool isLoading;
  final String? errorMessage;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _nimController = TextEditingController();
  final _universityController = TextEditingController();
  final _studyProgramController = TextEditingController();
  final _whatsappController = TextEditingController();
  final _passwordController = TextEditingController();
  final _passwordConfirmationController = TextEditingController();
  bool _isPasswordVisible = false;
  bool _isRegisterMode = false;
  bool _hasEntered = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _hasEntered = true);
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _nimController.dispose();
    _universityController.dispose();
    _studyProgramController.dispose();
    _whatsappController.dispose();
    _passwordController.dispose();
    _passwordConfirmationController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (widget.isLoading || !_formKey.currentState!.validate()) return;
    if (_isRegisterMode) {
      await widget.onRegister(
        StudentRegistration(
          name: _nameController.text.trim(),
          email: _emailController.text.trim(),
          password: _passwordController.text,
          passwordConfirmation: _passwordConfirmationController.text,
          nim: _nimController.text.trim(),
          universityName: _universityController.text.trim(),
          studyProgram: _studyProgramController.text.trim(),
          whatsappNumber: _whatsappController.text.trim(),
        ),
      );
    } else {
      await widget.onSubmit(
        _emailController.text.trim(),
        _passwordController.text,
      );
    }
  }

  void _toggleMode() {
    if (widget.isLoading) return;
    setState(() {
      _isRegisterMode = !_isRegisterMode;
      _passwordController.clear();
      _passwordConfirmationController.clear();
    });
  }

  String? _requiredText(
    String? value, {
    required String label,
    required int maxLength,
  }) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return '$label wajib diisi.';
    if (text.length > maxLength) {
      return '$label maksimal $maxLength karakter.';
    }
    return null;
  }

  Widget _registrationTextField({
    required String keyName,
    required TextEditingController controller,
    required String label,
    required int maxLength,
    TextInputType? keyboardType,
  }) {
    return TextFormField(
      key: Key(keyName),
      controller: controller,
      keyboardType: keyboardType,
      textInputAction: TextInputAction.next,
      autocorrect: false,
      enabled: !widget.isLoading,
      decoration: InputDecoration(labelText: label),
      validator: (value) =>
          _requiredText(value, label: label, maxLength: maxLength),
    );
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    final enterDuration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 620);

    return Scaffold(
      body: PinjaminBackground(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 18,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 450),
                    child: AnimatedSlide(
                      offset: _hasEntered || reduceMotion
                          ? Offset.zero
                          : const Offset(0, 0.045),
                      duration: enterDuration,
                      curve: Curves.easeOutCubic,
                      child: AnimatedOpacity(
                        opacity: _hasEntered || reduceMotion ? 1 : 0,
                        duration: enterDuration,
                        curve: Curves.easeOut,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const CameraBookHero(),
                            const SizedBox(height: 5),
                            Text(
                              'PINJAM[in]',
                              style: Theme.of(context).textTheme.labelLarge
                                  ?.copyWith(
                                    color: PinjaminColors.deepInk.withValues(
                                      alpha: 0.72,
                                    ),
                                    letterSpacing: 3.2,
                                    fontWeight: FontWeight.w800,
                                  ),
                            ),
                            const SizedBox(height: 9),
                            Text(
                              'Barang baik, cerita baru.',
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.headlineSmall
                                  ?.copyWith(fontSize: 26),
                            ),
                            const SizedBox(height: 7),
                            Text(
                              'Masuk untuk melanjutkan perjalanan pinjam-meminjam.',
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                            const SizedBox(height: 25),
                            _buildLoginCard(context),
                            const SizedBox(height: 18),
                            Text(
                              'Pinjam[in] · berbagi dengan lebih mudah',
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.labelMedium
                                  ?.copyWith(
                                    color: PinjaminColors.deepInk.withValues(
                                      alpha: 0.62,
                                    ),
                                  ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildLoginCard(BuildContext context) {
    return Card(
      key: const Key('login.card'),
      elevation: 3,
      color: Colors.white.withValues(alpha: 0.94),
      surfaceTintColor: Colors.transparent,
      shadowColor: PinjaminColors.deepInk.withValues(alpha: 0.12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(26),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.85)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 23, 22, 22),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _isRegisterMode ? 'Buat akun mahasiswa' : 'Selamat datang',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 5),
              Text(
                _isRegisterMode
                    ? 'Lengkapi data untuk membuat akun Pinjam[in].'
                    : 'Masukkan email dan kata sandi akun Anda.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 21),
              if (_isRegisterMode) ...[
                _registrationTextField(
                  keyName: 'register.name',
                  controller: _nameController,
                  label: 'Nama',
                  maxLength: 255,
                ),
                const SizedBox(height: 14),
              ],
              TextFormField(
                key: Key(_isRegisterMode ? 'register.email' : 'login.email'),
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.username],
                autocorrect: false,
                enabled: !widget.isLoading,
                decoration: const InputDecoration(
                  labelText: 'Email',
                  hintText: 'nama@email.com',
                  prefixIcon: Icon(Icons.alternate_email_rounded),
                ),
                validator: (value) {
                  final email = value?.trim() ?? '';
                  if (email.isEmpty) return 'Email wajib diisi.';
                  if (email.length > 255) {
                    return 'Email maksimal 255 karakter.';
                  }
                  if (!email.contains('@')) return 'Masukkan email yang valid.';
                  return null;
                },
              ),
              const SizedBox(height: 14),
              if (_isRegisterMode) ...[
                _registrationTextField(
                  keyName: 'register.nim',
                  controller: _nimController,
                  label: 'NIM',
                  maxLength: 30,
                ),
                const SizedBox(height: 14),
                _registrationTextField(
                  keyName: 'register.university',
                  controller: _universityController,
                  label: 'Universitas',
                  maxLength: 150,
                ),
                const SizedBox(height: 14),
                _registrationTextField(
                  keyName: 'register.study_program',
                  controller: _studyProgramController,
                  label: 'Program studi',
                  maxLength: 100,
                ),
                const SizedBox(height: 14),
                _registrationTextField(
                  keyName: 'register.whatsapp',
                  controller: _whatsappController,
                  label: 'Nomor WhatsApp',
                  maxLength: 20,
                  keyboardType: TextInputType.phone,
                ),
                const SizedBox(height: 14),
              ],
              TextFormField(
                key: Key(
                  _isRegisterMode ? 'register.password' : 'login.password',
                ),
                controller: _passwordController,
                obscureText: !_isPasswordVisible,
                textInputAction: _isRegisterMode
                    ? TextInputAction.next
                    : TextInputAction.done,
                autofillHints: const [AutofillHints.password],
                enabled: !widget.isLoading,
                onFieldSubmitted: _isRegisterMode ? null : (_) => _submit(),
                decoration: InputDecoration(
                  labelText: 'Kata sandi',
                  prefixIcon: const Icon(Icons.lock_outline_rounded),
                  suffixIcon: IconButton(
                    tooltip: _isPasswordVisible
                        ? 'Sembunyikan kata sandi'
                        : 'Tampilkan kata sandi',
                    onPressed: widget.isLoading
                        ? null
                        : () => setState(
                            () => _isPasswordVisible = !_isPasswordVisible,
                          ),
                    icon: Icon(
                      _isPasswordVisible
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                    ),
                  ),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Kata sandi wajib diisi.';
                  }
                  if (_isRegisterMode && value.length < 8) {
                    return 'Kata sandi minimal 8 karakter.';
                  }
                  return null;
                },
              ),
              if (_isRegisterMode) ...[
                const SizedBox(height: 14),
                TextFormField(
                  key: const Key('register.password_confirmation'),
                  controller: _passwordConfirmationController,
                  obscureText: !_isPasswordVisible,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.newPassword],
                  enabled: !widget.isLoading,
                  onFieldSubmitted: (_) => _submit(),
                  decoration: const InputDecoration(
                    labelText: 'Konfirmasi kata sandi',
                    prefixIcon: Icon(Icons.lock_outline_rounded),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Konfirmasi kata sandi wajib diisi.';
                    }
                    if (value != _passwordController.text) {
                      return 'Konfirmasi kata sandi tidak cocok.';
                    }
                    return null;
                  },
                ),
              ],
              if (widget.errorMessage case final message?) ...[
                const SizedBox(height: 15),
                Semantics(
                  liveRegion: true,
                  child: Container(
                    key: const Key('login.error'),
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF0EC),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: PinjaminColors.warmSunsetPeach),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.info_outline_rounded,
                          color: Color(0xFF9A4E3D),
                          size: 20,
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            message,
                            style: const TextStyle(
                              color: Color(0xFF713B31),
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 21),
              SizedBox(
                height: 54,
                child: FilledButton(
                  key: Key(
                    _isRegisterMode ? 'register.submit' : 'login.submit',
                  ),
                  onPressed: widget.isLoading ? null : _submit,
                  style: FilledButton.styleFrom(
                    backgroundColor: PinjaminColors.deepInk,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: AnimatedSwitcher(
                    duration: MediaQuery.of(context).disableAnimations
                        ? Duration.zero
                        : const Duration(milliseconds: 180),
                    child: widget.isLoading
                        ? const SizedBox(
                            key: Key('login.loading'),
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.4,
                              color: Colors.white,
                            ),
                          )
                        : Row(
                            key: Key('login.label'),
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                _isRegisterMode ? 'Buat akun' : 'Masuk',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              SizedBox(width: 9),
                              Icon(Icons.arrow_forward_rounded, size: 19),
                            ],
                          ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              TextButton(
                key: const Key('login.mode_toggle'),
                onPressed: widget.isLoading ? null : _toggleMode,
                child: Text(
                  _isRegisterMode
                      ? 'Sudah punya akun? Masuk'
                      : 'Belum punya akun? Buat akun',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
