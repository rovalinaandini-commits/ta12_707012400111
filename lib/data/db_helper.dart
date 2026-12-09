
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import 'note_model.dart';

class DBHelper {
  DBHelper._();

  static final DBHelper instance = DBHelper._();

  Database? _db;

  final Uuid _uuid = const Uuid();

  Database get database {
    if (_db == null) {
      throw Exception('Database belum diinisialisasi.');
    }

    return _db!;
  }

  // =====================================================
  // 1. INISIALISASI DATABASE
  // =====================================================

  Future<void> initDatabase() async {
    if (_db != null) return;

    final dbPath = p.join(
      await getDatabasesPath(),
      'silapor_offline.db',
    );

    _db = await openDatabase(
      dbPath,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE laporan_lokal (
            user_id TEXT NOT NULL,
            id TEXT NOT NULL,
            judul TEXT NOT NULL,
            isi TEXT NOT NULL,
            tanggal TEXT NOT NULL,
            deleted INTEGER NOT NULL DEFAULT 0,
            dirty INTEGER NOT NULL DEFAULT 1,
            revision INTEGER NOT NULL DEFAULT 1,
            PRIMARY KEY (user_id, id)
          )
        ''');
      },
    );
  }

  // =====================================================
  // 2. READ: MENGAMBIL LAPORAN
  // =====================================================

  Future<List<NoteItem>> getLaporan(
    String userId, {
    bool isPetugas = false,
  }) async {
    final result = await database.query(
      'laporan_lokal',
      where: isPetugas
          ? 'deleted = 0'
          : 'user_id = ? AND deleted = 0',
      whereArgs: isPetugas ? null : [userId],
      orderBy: 'tanggal DESC',
    );

    return result.map(NoteItem.fromSqlite).toList();
  }

  // =====================================================
  // 3. MENGHITUNG PENDING SYNC
  // =====================================================

  Future<int> countPending(
    String userId, {
    bool isPetugas = false,
  }) async {
    // Petugas tidak melakukan perubahan data,
    // sehingga tidak memiliki proses upload pending.
    if (isPetugas) return 0;

    final result = await database.rawQuery(
      '''
      SELECT COUNT(*) AS total
      FROM laporan_lokal
      WHERE user_id = ? AND dirty = 1
      ''',
      [userId],
    );

    return Sqflite.firstIntValue(result) ?? 0;
  }

  // =====================================================
  // 4. CREATE: MENAMBAHKAN LAPORAN
  // =====================================================

  Future<void> tambahLaporan({
    required String userId,
    required String judul,
    required String isi,
    required String tanggal,
    required bool isPetugas,
  }) async {
    _pastikanWarga(isPetugas);

    final item = NoteItem(
      userId: userId,
      id: _uuid.v4(),
      judul: judul.trim(),
      isi: isi.trim(),
      tanggal: tanggal,
      deleted: false,
      dirty: true,
      revision: 1,
    );

    await database.insert(
      'laporan_lokal',
      item.toSqlite(),
    );
  }

  // =====================================================
  // 5. UPDATE: MENGUBAH LAPORAN
  // =====================================================

  Future<void> editLaporan(
    NoteItem item, {
    required String judul,
    required String isi,
    required String tanggal,
    required bool isPetugas,
  }) async {
    _pastikanWarga(isPetugas);

    final result = await database.update(
      'laporan_lokal',
      {
        'judul': judul.trim(),
        'isi': isi.trim(),
        'tanggal': tanggal,
        'dirty': 1,
        'revision': item.revision + 1,
      },
      where: 'user_id = ? AND id = ? AND deleted = 0',
      whereArgs: [
        item.userId,
        item.id,
      ],
    );

    if (result == 0) {
      throw Exception(
        'Laporan tidak ditemukan atau sudah dihapus.',
      );
    }
  }

  // =====================================================
  // 6. DELETE: SOFT DELETE LAPORAN
  // =====================================================

  Future<void> hapusLaporan(
    NoteItem item, {
    required bool isPetugas,
  }) async {
    _pastikanWarga(isPetugas);

    final result = await database.update(
      'laporan_lokal',
      {
        'deleted': 1,
        'dirty': 1,
        'revision': item.revision + 1,
      },
      where: 'user_id = ? AND id = ? AND deleted = 0',
      whereArgs: [
        item.userId,
        item.id,
      ],
    );

    if (result == 0) {
      throw Exception(
        'Laporan tidak ditemukan atau sudah dihapus.',
      );
    }
  }

  // =====================================================
  // 7. UNDO: MENGEMBALIKAN LAPORAN
  // =====================================================

  Future<void> undoHapus(
    NoteItem item, {
    required bool isPetugas,
  }) async {
    _pastikanWarga(isPetugas);

    final result = await database.update(
      'laporan_lokal',
      {
        'deleted': 0,
        'dirty': 1,
        'revision': item.revision + 2,
      },
      where: 'user_id = ? AND id = ? AND deleted = 1',
      whereArgs: [
        item.userId,
        item.id,
      ],
    );

    if (result == 0) {
      throw Exception(
        'Laporan tidak dapat dikembalikan.',
      );
    }
  }

  // =====================================================
  // 8. PEMERIKSAAN HAK AKSES
  // =====================================================

  void _pastikanWarga(bool isPetugas) {
    if (isPetugas) {
      throw Exception(
        'Akses ditolak. Petugas hanya dapat melihat laporan.',
      );
    }
  }

  // =====================================================
  // 9. SINKRONISASI SQLITE DAN SUPABASE
  // =====================================================

  Future<void> sync(
    String userId, {
    bool isPetugas = false,
  }) async {
    final supabase = Supabase.instance.client;

    // Pastikan pengguna yang melakukan sinkronisasi
    // merupakan pengguna yang sedang login.
    final currentUser = supabase.auth.currentUser;

    if (currentUser == null || currentUser.id != userId) {
      throw Exception('Sesi pengguna tidak valid.');
    }

    // -------------------------------------------------
    // A. UPLOAD DATA LOKAL KE SUPABASE
    // -------------------------------------------------

    // Petugas hanya membaca data.
    // Karena itu, petugas tidak boleh mengirim perubahan
    // lokal ke Supabase.
    if (!isPetugas) {
      final dirtyRows = await database.query(
        'laporan_lokal',
        where: 'user_id = ? AND dirty = 1',
        whereArgs: [userId],
      );

      for (final row in dirtyRows) {
        final item = NoteItem.fromSqlite(row);

        await supabase
            .from('laporan_fasilitas')
            .upsert(
              item.toSupabase(),
              onConflict: 'user_id,id',
            );

        // Dirty hanya dihapus jika revision belum berubah
        // selama proses upload berlangsung.
        await database.update(
          'laporan_lokal',
          {
            'dirty': 0,
          },
          where: '''
            user_id = ?
            AND id = ?
            AND revision = ?
            AND dirty = 1
          ''',
          whereArgs: [
            item.userId,
            item.id,
            item.revision,
          ],
        );
      }
    }

    // -------------------------------------------------
    // B. DOWNLOAD DATA DARI SUPABASE
    // -------------------------------------------------

    // RLS menentukan data yang boleh diterima:
    // Warga   = laporan miliknya sendiri.
    // Petugas = seluruh laporan.
    final remote = await supabase
        .from('laporan_fasilitas')
        .select();

    // -------------------------------------------------
    // C. SIMPAN DATA HASIL DOWNLOAD KE SQLITE
    // -------------------------------------------------

    await database.transaction((txn) async {
      for (final row in remote) {
        final remoteUserId = row['user_id'] as String;
        final remoteId = row['id'] as String;

        // Periksa apakah laporan sudah ada di SQLite.
        final existing = await txn.query(
          'laporan_lokal',
          columns: [
            'dirty',
            'revision',
          ],
          where: 'user_id = ? AND id = ?',
          whereArgs: [
            remoteUserId,
            remoteId,
          ],
        );

        // Jangan menimpa perubahan lokal yang belum
        // berhasil dikirim ke Supabase.
        if (existing.isNotEmpty &&
            existing.first['dirty'] == 1) {
          continue;
        }

        await txn.insert(
          'laporan_lokal',
          {
            'user_id': remoteUserId,
            'id': remoteId,
            'judul': row['judul'],
            'isi': row['isi'],
            'tanggal': row['tanggal'],
            'deleted': row['deleted'] == true ? 1 : 0,
            'dirty': 0,
            'revision': existing.isEmpty
                ? 1
                : existing.first['revision'],
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }
}
