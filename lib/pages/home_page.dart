
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/db_helper.dart';
import '../data/note_model.dart';
import '../utils/snackbar_helper.dart';

import 'notes_page.dart';
import 'profile_page.dart';

class HomePage extends StatefulWidget {
  final User user;
  final bool isDark;
  final ValueChanged<bool> onThemeChanged;

  const HomePage({
    super.key,
    required this.user,
    required this.isDark,
    required this.onThemeChanged,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  // =====================================================
  // 1. VARIABEL HALAMAN
  // =====================================================

  int _selectedIndex = 0;

  List<NoteItem> _notes = [];

  int _pendingCount = 0;

  String _role = 'warga';

  bool _isRoleLoaded = false;
  bool _isLoading = true;
  bool _isOnline = true;
  bool _isSyncing = false;

  String? _errorMessage;

  StreamSubscription<List<ConnectivityResult>>? _connSub;

  bool get _isPetugas => _role == 'petugas';

  @override
  void initState() {
    super.initState();

    _loadRoleAndSync();

    // Memantau perubahan koneksi internet.
    _connSub = Connectivity()
        .onConnectivityChanged
        .listen((results) {
      final online = !results.contains(
        ConnectivityResult.none,
      );

      if (!mounted) return;

      final wasOffline = !_isOnline;

      setState(() {
        _isOnline = online;
      });

      // Sinkronisasi otomatis ketika internet kembali.
      if (online && wasOffline && _isRoleLoaded) {
        _syncNow(silent: true);
      }
    });
  }

  @override
  void dispose() {
    _connSub?.cancel();
    super.dispose();
  }

  // =====================================================
  // 2. MEMBACA ROLE PENGGUNA
  // =====================================================

  Future<void> _loadRoleAndSync() async {
    try {
      final profile = await Supabase.instance.client
          .from('profiles')
          .select('role')
          .eq('id', widget.user.id)
          .single();

      final role = profile['role'] as String;

      if (role != 'petugas' && role != 'warga') {
        throw Exception('Role pengguna tidak valid.');
      }

      if (!mounted) return;

      setState(() {
        _role = role;
        _isRoleLoaded = true;
        _errorMessage = null;
      });

      await _loadLocalAndSync();
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _errorMessage =
            'Gagal membaca data akun. Periksa profil pengguna dan koneksi internet.';
        _isLoading = false;
      });
    }
  }

  // =====================================================
  // 3. MENGAMBIL DATA LAPORAN LOKAL
  // =====================================================

  Future<void> _loadLocal() async {
    final notes = await DBHelper.instance.getLaporan(
      widget.user.id,
      isPetugas: _isPetugas,
    );

    final pending = await DBHelper.instance.countPending(
      widget.user.id,
      isPetugas: _isPetugas,
    );

    if (!mounted) return;

    setState(() {
      _notes = notes;
      _pendingCount = pending;
    });
  }

  // =====================================================
  // 4. MEMUAT DATA DAN MENJALANKAN SINKRONISASI
  // =====================================================

  Future<void> _loadLocalAndSync() async {
    if (!_isRoleLoaded) return;

    try {
      // Tampilkan data lokal terlebih dahulu.
      await _loadLocal();

      // Sinkronisasi jika tersedia koneksi internet.
      if (_isOnline) {
        await _syncNow(silent: true);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Gagal memuat laporan.';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // =====================================================
  // 5. SINKRONISASI SQLITE DAN SUPABASE
  // =====================================================

  Future<void> _syncNow({
    bool silent = false,
  }) async {
    if (_isSyncing || !_isRoleLoaded) return;

    if (!_isOnline) {
      if (mounted && !silent) {
        SnackbarHelper.showInfo(
          context,
          'Tidak ada koneksi internet. Data tetap tersimpan di perangkat.',
        );
      }
      return;
    }

    setState(() {
      _isSyncing = true;
    });

    try {
      await DBHelper.instance.sync(
        widget.user.id,
        isPetugas: _isPetugas,
      );

      await _loadLocal();

      if (mounted && !silent) {
        SnackbarHelper.showSuccess(
          context,
          'Sinkronisasi laporan berhasil.',
        );
      }
    } catch (e) {
      try {
        await _loadLocal();
      } catch (_) {}

      if (mounted && !silent) {
        SnackbarHelper.showError(
          context,
          'Sinkronisasi tertunda. Data tetap tersimpan di perangkat.',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSyncing = false;
        });
      }
    }
  }

  // =====================================================
  // 6. HALAMAN BERANDA
  // =====================================================

  Widget _buildHome() {
    final email = widget.user.email ?? 'Pengguna';

    final recent = _notes.take(3).toList();

    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('SiLapor'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Chip(
              avatar: Icon(
                _isOnline
                    ? Icons.cloud_done
                    : Icons.cloud_off,
                size: 17,
              ),
              label: Text(
                _isSyncing
                    ? 'Menyinkronkan'
                    : _isOnline
                        ? 'Online'
                        : 'Offline',
              ),
            ),
          ),
        ],
      ),

      body: RefreshIndicator(
        onRefresh: _loadLocalAndSync,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Halo, ${email.split('@').first}!',
              style: Theme.of(context)
                  .textTheme
                  .headlineSmall
                  ?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),

            const SizedBox(height: 8),

            Text(
              _isPetugas
                  ? 'Pantau laporan kerusakan fasilitas publik yang masuk.'
                  : 'Laporkan kerusakan fasilitas publik di sekitar Anda.',
            ),

            const SizedBox(height: 12),

            // Identitas jenis akun.
            Align(
              alignment: Alignment.centerLeft,
              child: Chip(
                avatar: Icon(
                  _isPetugas
                      ? Icons.admin_panel_settings
                      : Icons.person_outline,
                  size: 18,
                ),
                label: Text(
                  _isPetugas
                      ? 'Akun Petugas'
                      : 'Akun Warga',
                ),
                backgroundColor: _isPetugas
                    ? colors.primaryContainer
                    : colors.secondaryContainer,
              ),
            ),

            const SizedBox(height: 20),

            // Statistik laporan.
            Row(
              children: [
                Expanded(
                  child: _statCard(
                    'Total Laporan',
                    _notes.length.toString(),
                    Icons.assignment_outlined,
                    colors.primaryContainer,
                  ),
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: _statCard(
                    'Pending Sync',
                    _pendingCount.toString(),
                    Icons.sync,
                    colors.tertiaryContainer,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 20),

            // Tombol tindakan sesuai role.
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () {
                      setState(() {
                        _selectedIndex = 1;
                      });
                    },
                    icon: Icon(
                      _isPetugas
                          ? Icons.visibility_outlined
                          : Icons.add,
                    ),
                    label: Text(
                      _isPetugas
                          ? 'Lihat Laporan'
                          : 'Buat Laporan',
                    ),
                  ),
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: _isSyncing
                        ? null
                        : () => _syncNow(),
                    icon: const Icon(Icons.sync),
                    label: const Text('Sinkronkan'),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 25),

            // Daftar laporan terbaru.
            Text(
              _isPetugas
                  ? 'Laporan Terbaru'
                  : 'Laporan Saya',
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),

            const SizedBox(height: 10),

            if (recent.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    _isPetugas
                        ? 'Belum ada laporan yang tersedia.'
                        : 'Belum ada laporan. Silakan buat laporan pertama.',
                  ),
                ),
              )
            else
              ...recent.map(
                (note) => Card(
                  child: ListTile(
                    leading: const Icon(
                      Icons.report_outlined,
                    ),
                    title: Text(note.judul),
                    subtitle: Text(
                      '${note.tanggal} • ${note.isi}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: Icon(
                      note.dirty
                          ? Icons.schedule
                          : Icons.check_circle,
                      color: note.dirty
                          ? Colors.orange
                          : colors.primary,
                    ),
                    onTap: () {
                      setState(() {
                        _selectedIndex = 1;
                      });
                    },
                  ),
                ),
              ),

            const SizedBox(height: 20),

            // Keterangan sesuai jenis akun.
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      _isPetugas
                          ? Icons.admin_panel_settings
                          : Icons.info_outline,
                      color: colors.primary,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _isPetugas
                            ? 'Anda masuk sebagai Petugas. Anda dapat melihat dan memantau seluruh laporan, tetapi tidak dapat menambah, mengedit, atau menghapus laporan.'
                            : 'Anda masuk sebagai Warga. Anda dapat membuat, melihat, mengedit, dan menghapus laporan milik sendiri.',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =====================================================
  // 7. KARTU STATISTIK
  // =====================================================

  Widget _statCard(
    String label,
    String value,
    IconData icon,
    Color background,
  ) {
    return Card(
      color: background,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon),

            const SizedBox(height: 12),

            Text(
              value,
              style: Theme.of(context)
                  .textTheme
                  .headlineMedium
                  ?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),

            Text(label),
          ],
        ),
      ),
    );
  }

  // =====================================================
  // 8. TAMPILAN LOADING
  // =====================================================

  Widget _buildLoading() {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('Memuat data SiLapor...'),
          ],
        ),
      ),
    );
  }

  // =====================================================
  // 9. TAMPILAN ERROR
  // =====================================================

  Widget _buildError() {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline,
                color: Colors.red,
                size: 48,
              ),

              const SizedBox(height: 16),

              Text(
                _errorMessage ?? 'Terjadi kesalahan.',
                textAlign: TextAlign.center,
              ),

              const SizedBox(height: 20),

              FilledButton.icon(
                onPressed: () {
                  setState(() {
                    _isLoading = true;
                    _errorMessage = null;
                    _isRoleLoaded = false;
                  });

                  _loadRoleAndSync();
                },
                icon: const Icon(Icons.refresh),
                label: const Text('Coba Lagi'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // =====================================================
  // 10. TAMPILAN UTAMA DAN BOTTOM NAVIGATION
  // =====================================================

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return _buildLoading();
    }

    if (_errorMessage != null) {
      return _buildError();
    }

    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          // Tab Beranda.
          _buildHome(),

          // Tab Laporan.
          NotesPage(
            userId: widget.user.id,
            notes: _notes,
            pendingCount: _pendingCount,
            isSyncing: _isSyncing,
            isPetugas: _isPetugas,
            onDataChanged: _loadLocalAndSync,
            onSyncPressed: () => _syncNow(),
          ),

          // Tab Profil.
          ProfilePage(
            user: widget.user,
            totalNotes: _notes.length,
            pendingCount: _pendingCount,
            isDark: widget.isDark,
            isSyncing: _isSyncing,
            onThemeChanged: widget.onThemeChanged,
            onSyncPressed: () => _syncNow(),
          ),
        ],
      ),

      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() {
            _selectedIndex = index;
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Beranda',
          ),

          NavigationDestination(
            icon: Icon(Icons.assignment_outlined),
            selectedIcon: Icon(Icons.assignment),
            label: 'Laporan',
          ),

          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profil',
          ),
        ],
      ),
    );
  }
}
