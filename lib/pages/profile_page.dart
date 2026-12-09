
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../utils/snackbar_helper.dart';

class ProfilePage extends StatelessWidget {
  final User user;

  final int totalNotes;
  final int pendingCount;

  final bool isDark;
  final bool isSyncing;

  final ValueChanged<bool> onThemeChanged;
  final VoidCallback onSyncPressed;

  const ProfilePage({
    super.key,
    required this.user,
    required this.totalNotes,
    required this.pendingCount,
    required this.isDark,
    required this.isSyncing,
    required this.onThemeChanged,
    required this.onSyncPressed,
  });

  Future<void> _confirmLogout(BuildContext context) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar dari Akun?'),

        content: Text(
          pendingCount > 0
              ? 'Masih ada $pendingCount laporan yang belum disinkronkan. Data tetap tersimpan di perangkat.'
              : 'Apakah Anda yakin ingin keluar?',
        ),

        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),

          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );

    if (result == true) {
      try {
        await Supabase.instance.client.auth.signOut();
      } catch (e) {
        if (context.mounted) {
          SnackbarHelper.showError(
            context,
            'Gagal keluar dari akun.',
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    final email = user.email ?? 'Pengguna SiLapor';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profil'),
      ),

      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Center(
            child: Column(
              children: [
                CircleAvatar(
                  radius: 42,
                  backgroundColor: colors.primaryContainer,
                  child: Icon(
                    Icons.person,
                    size: 45,
                    color: colors.primary,
                  ),
                ),

                const SizedBox(height: 12),

                Text(
                  email.split('@').first,
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),

                Text(
                  email,
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 25),

          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Statistik Laporan',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 12),

                  Text('Total laporan aktif: $totalNotes'),

                  Text('Pending Sync: $pendingCount'),
                ],
              ),
            ),
          ),

          const SizedBox(height: 12),

          Card(
            child: SwitchListTile(
              secondary: Icon(
                isDark
                    ? Icons.dark_mode
                    : Icons.light_mode,
              ),

              title: const Text('Mode Gelap'),

              subtitle: const Text(
                'Tersimpan otomatis di perangkat',
              ),

              value: isDark,

              onChanged: (value) {
                onThemeChanged(value);

                SnackbarHelper.showInfo(
                  context,
                  value
                      ? 'Mode gelap diaktifkan.'
                      : 'Mode terang diaktifkan.',
                );
              },
            ),
          ),

          const SizedBox(height: 20),

          FilledButton.icon(
            onPressed: isSyncing ? null : onSyncPressed,
            icon: const Icon(Icons.sync),
            label: Text(
              isSyncing
                  ? 'Menyinkronkan...'
                  : 'Sinkronkan Data',
            ),
          ),

          const SizedBox(height: 12),

          OutlinedButton.icon(
            onPressed: () => _confirmLogout(context),
            style: OutlinedButton.styleFrom(
              foregroundColor: colors.error,
            ),
            icon: const Icon(Icons.logout),
            label: const Text('Keluar'),
          ),
        ],
      ),
    );
  }
}
