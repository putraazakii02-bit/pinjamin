import 'package:material_ui/material_ui.dart';

import '../auth/auth_service.dart';
import '../theme/pinjamin_colors.dart';
import '../widgets/camera_book_hero.dart';
import '../widgets/pinjamin_background.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({
    super.key,
    required this.user,
    required this.onBack,
    required this.onLogout,
  });

  final AuthenticatedUser user;
  final VoidCallback onBack;
  final Future<void> Function() onLogout;

  @override
  Widget build(BuildContext context) {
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
                        onPressed: onBack,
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
                              _ProfileValue(
                                label: 'Foto profil',
                                value: profile['profile_photo_path'],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    OutlinedButton.icon(
                      key: const Key('profile.logout'),
                      onPressed: onLogout,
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
