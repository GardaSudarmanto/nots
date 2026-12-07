import 'package:flutter_test/flutter_test.dart';
import 'package:nots/domain/task.dart';
import 'package:nots/domain/task_logic.dart';

import '../helpers/fake_task_repository.dart';

void main() {
  final due = DateTime(2026, 12, 15, 23, 59);
  final tasks = [
    makeTask(id: 'a', title: 'UTS', course: 'Statistika', dueAt: due),
    makeTask(
      id: 'b',
      title: 'Asistensi',
      course: 'PKM',
      dueAt: DateTime(2026, 12, 10, 14),
      sourceSnippet: 'eh jangan lupa asistensi PKM kamis jam dua siang',
    ),
    makeTask(
      id: 'c',
      title: 'Laporan praktikum',
      notes: 'Bab 3 pakai template dosen',
      dueAt: DateTime(2026, 12, 9),
      status: TaskStatus.done,
      completedAt: DateTime(2026, 12, 8),
    ),
    makeTask(
      id: 'd',
      title: 'Kuis statistika (dihapus)',
      dueAt: due,
      status: TaskStatus.deleted,
    ),
  ];

  List<String> ids(String q) => searchTasks(tasks, q).map((t) => t.id).toList();

  test('judul, matkul, catatan & teks sumber; tanpa beda huruf/aksen', () {
    expect(ids('statistika'), ['a']); // yang dihapus tidak ikut
    expect(ids('STATISTIKA uts'), ['a']);
    expect(ids('dua siang'), ['b']);
    expect(ids('template'), ['c']);
    expect(ids('Práktikum'), ['c']);
  });

  test('semua kata harus cocok; kueri kosong → tidak ada hasil', () {
    expect(ids('uts fisika'), isEmpty);
    expect(ids('   '), isEmpty);
  });

  test('aktif (tenggat terdekat) sebelum yang selesai', () {
    expect(ids('a'), ['b', 'a', 'c']);
  });

  test('clipSnippet memotong ke batas rules', () {
    expect(clipSnippet('  '), isNull);
    expect(clipSnippet('x' * 600)!.length, kMaxSourceSnippet);
  });
}
