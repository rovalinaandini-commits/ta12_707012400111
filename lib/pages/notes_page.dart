
import 'package:flutter/material.dart';

import '../data/note_model.dart';
import '../data/db_helper.dart';
import '../utils/snackbar_helper.dart';

class NotesPage extends StatefulWidget {
  final String userId;
  final List<NoteItem> notes;
  final Future<void> Function() onDataChanged;
  final VoidCallback onSyncPressed;
  final int pendingCount;
  final bool isSyncing;
  final bool isPetugas;

  const NotesPage({
    super.key,
    required this.userId,
    required this.notes,
    required this.onDataChanged,
    required this.onSyncPressed,
    required this.pendingCount,
    required this.isSyncing,
    required this.isPetugas,
  });

  @override
  State<NotesPage> createState() => _NotesPageState();
}

class _NotesPageState extends State<NotesPage> {
  String _query = '';

  // =====================================================
  // 1. FORM TAMBAH DAN EDIT LAPORAN
  // =====================================================

  Future<void> _openForm({NoteItem? editItem}) async {
    // Petugas hanya boleh melihat laporan.
    if (widget.isPetugas) return;

    final judulCtrl = TextEditingController(
      text: editItem?.judul ?? '',
    );

    final isiCtrl = TextEditingController(
      text: editItem?.isi ?? '',
    );

    DateTime pickedDate = editItem != null
        ? DateTime.tryParse(editItem.tanggal) ?? DateTime.now()
        : DateTime.now();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setSheetState) {
          final dateStr =
              pickedDate.toIso8601String().substring(0, 10);

          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              20,
              20,
              MediaQuery.of(sheetCtx).viewInsets.bottom + 20,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    editItem == null
                        ? 'Tambah Laporan'
                        : 'Edit Laporan',
                    style: Theme.of(sheetCtx)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),

                  const SizedBox(height: 16),

                  TextField(
                    controller: judulCtrl,
                    maxLength: 100,
                    decoration: const InputDecoration(
                      labelText: 'Nama Lokasi / Masalah',
                      hintText: 'Contoh: Jalan Berlubang',
                      border: OutlineInputBorder(),
                    ),
                  ),

                  const SizedBox(height: 10),

                  TextField(
                    controller: isiCtrl,
                    maxLines: 4,
                    maxLength: 2000,
                    decoration: const InputDecoration(
                      labelText: 'Deskripsi & Tingkat Kerusakan',
                      hintText: 'Jelaskan kondisi fasilitas...',
                      border: OutlineInputBorder(),
                    ),
                  ),

                  const SizedBox(height: 10),

                  OutlinedButton.icon(
                    onPressed: () async {
                      final date = await showDatePicker(
                        context: sheetCtx,
                        initialDate: pickedDate,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2035),
                      );

                      if (date != null) {
                        setSheetState(() {
                          pickedDate = date;
                        });
                      }
                    },
                    icon: const Icon(Icons.calendar_month),
                    label: Text('Tanggal: $dateStr'),
                  ),

                  const SizedBox(height: 16),

                  FilledButton(
                    onPressed: () async {
                      if (judulCtrl.text.trim().isEmpty ||
                          isiCtrl.text.trim().isEmpty) {
                        SnackbarHelper.showError(
                          context,
                          'Nama lokasi dan deskripsi wajib diisi.',
                        );
                        return;
                      }

                      try {
                        if (editItem == null) {
                          await DBHelper.instance.tambahLaporan(
                            userId: widget.userId,
                            judul: judulCtrl.text,
                            isi: isiCtrl.text,
                            tanggal: dateStr,
                            isPetugas: widget.isPetugas,
                          );

                          if (mounted) {
                            SnackbarHelper.showSuccess(
                              context,
                              'Laporan berhasil disimpan secara lokal.',
                            );
                          }
                        } else {
                          await DBHelper.instance.editLaporan(
                            editItem,
                            judul: judulCtrl.text,
                            isi: isiCtrl.text,
                            tanggal: dateStr,
                            isPetugas: widget.isPetugas,
                          );

                          if (mounted) {
                            SnackbarHelper.showInfo(
                              context,
                              'Laporan berhasil diperbarui.',
                            );
                          }
                        }

                        if (sheetCtx.mounted) {
                          Navigator.pop(sheetCtx);
                        }

                        await widget.onDataChanged();
                      } catch (e) {
                        if (mounted) {
                          SnackbarHelper.showError(
                            context,
                            'Gagal menyimpan laporan: $e',
                          );
                        }
                      }
                    },
                    child: const Text('Simpan Laporan'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    judulCtrl.dispose();
    isiCtrl.dispose();
  }

  // =====================================================
  // 2. HAPUS LAPORAN DAN UNDO
  // =====================================================

  Future<void> _deleteWithUndo(NoteItem item) async {
    // Petugas tidak diperbolehkan menghapus laporan.
    if (widget.isPetugas) return;

    try {
      await DBHelper.instance.hapusLaporan(
        item,
        isPetugas: widget.isPetugas,
      );

      await widget.onDataChanged();

      if (!mounted) return;

      SnackbarHelper.showUndo(
        context,
        message: 'Laporan "${item.judul}" dihapus.',
        onUndo: () async {
          try {
            await DBHelper.instance.undoHapus(
              item,
              isPetugas: widget.isPetugas,
            );

            await widget.onDataChanged();
          } catch (e) {
            if (mounted) {
              SnackbarHelper.showError(
                context,
                'Gagal mengembalikan laporan: $e',
              );
            }
          }
        },
      );
    } catch (e) {
      if (mounted) {
        SnackbarHelper.showError(
          context,
          'Gagal menghapus laporan: $e',
        );
      }
    }
  }

  // =====================================================
  // 3. TAMPILAN DAFTAR LAPORAN
  // =====================================================

  @override
  Widget build(BuildContext context) {
    final filtered = widget.notes.where((note) {
      final q = _query.toLowerCase();

      return note.judul.toLowerCase().contains(q) ||
          note.isi.toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.isPetugas
              ? 'Daftar Semua Laporan'
              : 'Daftar Laporan (${widget.pendingCount} pending)',
        ),
        actions: [
          IconButton(
            tooltip: 'Sinkronkan',
            onPressed: widget.isSyncing
                ? null
                : widget.onSyncPressed,
            icon: const Icon(Icons.sync),
          ),
        ],
      ),

      // Tombol tambah hanya ditampilkan untuk Warga.
      floatingActionButton: widget.isPetugas
          ? null
          : FloatingActionButton(
              onPressed: () => _openForm(),
              tooltip: 'Tambah Laporan',
              child: const Icon(Icons.add),
            ),

      body: Column(
        children: [
          // Keterangan hak akses Petugas.
          if (widget.isPetugas)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context)
                    .colorScheme
                    .primaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Row(
                children: [
                  Icon(Icons.visibility_outlined),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Mode Petugas: Anda hanya dapat melihat '
                      'dan memantau laporan.',
                    ),
                  ),
                ],
              ),
            ),

          Padding(
            padding: const EdgeInsets.all(16),
            child: SearchBar(
              hintText: 'Cari laporan...',
              leading: const Icon(Icons.search),
              onChanged: (value) {
                setState(() {
                  _query = value;
                });
              },
            ),
          ),

          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Text(
                      _query.isEmpty
                          ? 'Belum ada laporan.'
                          : 'Laporan tidak ditemukan.',
                    ),
                  )
                : ListView.builder(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      4,
                      16,
                      widget.isPetugas ? 16 : 88,
                    ),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final note = filtered[index];

                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          leading: const CircleAvatar(
                            child: Icon(
                              Icons.report_problem_outlined,
                            ),
                          ),

                          title: Text(
                            note.judul,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                            ),
                          ),

                          subtitle: Text(
                            '${note.tanggal}\n${note.isi}',
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                          ),

                          isThreeLine: true,

                          // Tombol edit dan hapus hanya untuk Warga.
                          trailing: widget.isPetugas
                              ? null
                              : Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      tooltip: 'Edit laporan',
                                      icon: const Icon(
                                        Icons.edit_outlined,
                                      ),
                                      onPressed: () {
                                        _openForm(editItem: note);
                                      },
                                    ),
                                    IconButton(
                                      tooltip: 'Hapus laporan',
                                      icon: const Icon(
                                        Icons.delete_outline,
                                      ),
                                      onPressed: () {
                                        _deleteWithUndo(note);
                                      },
                                    ),
                                  ],
                                ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
