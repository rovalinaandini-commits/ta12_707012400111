
class NoteItem {
  final String userId;
  final String id;
  final String judul;
  final String isi;
  final String tanggal;

  final bool deleted;
  final bool dirty;
  final int revision;

  const NoteItem({
    required this.userId,
    required this.id,
    required this.judul,
    required this.isi,
    required this.tanggal,
    this.deleted = false,
    this.dirty = false,
    this.revision = 1,
  });

  factory NoteItem.fromSqlite(Map<String, Object?> map) {
    return NoteItem(
      userId: map['user_id'] as String,
      id: map['id'] as String,
      judul: map['judul'] as String,
      isi: map['isi'] as String,
      tanggal: map['tanggal'] as String,
      deleted: map['deleted'] == 1,
      dirty: map['dirty'] == 1,
      revision: map['revision'] as int,
    );
  }

  Map<String, Object?> toSqlite() {
    return {
      'user_id': userId,
      'id': id,
      'judul': judul,
      'isi': isi,
      'tanggal': tanggal,
      'deleted': deleted ? 1 : 0,
      'dirty': dirty ? 1 : 0,
      'revision': revision,
    };
  }

  Map<String, dynamic> toSupabase() {
    return {
      'user_id': userId,
      'id': id,
      'judul': judul,
      'isi': isi,
      'tanggal': tanggal,
      'deleted': deleted,
    };
  }
}
