import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:resetself/src/data/database/app_database.dart';
import 'package:resetself/src/data/repositories/user_profile_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  late AppDatabase database;
  late UserProfileRepository repository;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });
  setUp(() async {
    directory = await Directory.systemTemp.createTemp('resetself_selfie_test_');
    database = AppDatabase(pathOverride: p.join(directory.path, 'test.db'));
    repository = UserProfileRepository(database);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => directory.path,
        );
  });
  tearDown(() async {
    await database.close();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          null,
        );
    await directory.delete(recursive: true);
  });

  Future<File> tempPhoto(String name) async {
    final file = File(p.join(directory.path, name));
    await file.writeAsBytes(const [1, 2, 3, 4]);
    return file;
  }

  test('保存自拍时复制照片并可按时间读回', () async {
    final saved = await repository.saveSelfie(
      photo: await tempPhoto('shot.jpg'),
      note: '  今早起来有点沉  ',
      capturedAt: DateTime(2026, 11, 26, 9, 5),
    );

    expect(saved.note, '今早起来有点沉');
    expect(saved.hasNote, isTrue);

    final directoryPath = await repository.getSelfieDirectoryPath();
    final stored = File(p.join(directoryPath, saved.fileName));
    expect(await stored.exists(), isTrue);
    expect(await stored.readAsBytes(), const [1, 2, 3, 4]);

    expect((await repository.getSelfieRecords()).single.note, '今早起来有点沉');
    expect(
      (await repository.getLatestSelfie())!.capturedAt,
      DateTime(2026, 11, 26, 9, 5),
    );
    expect(await repository.countSelfiesOn(DateTime(2026, 11, 26)), 1);
    expect(await repository.countSelfiesOn(DateTime(2026, 11, 27)), 0);
  });

  test('按时间倒序返回，可改文字并连同照片一起删除', () async {
    final older = await repository.saveSelfie(
      photo: await tempPhoto('a.jpg'),
      note: 'older',
      capturedAt: DateTime(2026, 11, 25, 8),
    );
    final newer = await repository.saveSelfie(
      photo: await tempPhoto('b.jpg'),
      note: '',
      capturedAt: DateTime(2026, 11, 26, 8),
    );

    final records = await repository.getSelfieRecords();
    expect(records.map((record) => record.id), [newer.id, older.id]);

    await repository.updateSelfieNote(newer.id, '改过的这句话');
    expect((await repository.getLatestSelfie())!.note, '改过的这句话');

    final directoryPath = await repository.getSelfieDirectoryPath();
    final removed = File(p.join(directoryPath, older.fileName));
    expect(await removed.exists(), isTrue);
    await repository.deleteSelfie(older);
    expect(await removed.exists(), isFalse);
    expect((await repository.getSelfieRecords()).length, 1);
  });

  test('清空全部数据时照片文件也一并清除', () async {
    final saved = await repository.saveSelfie(
      photo: await tempPhoto('c.jpg'),
      note: 'keep',
    );
    final directoryPath = await repository.getSelfieDirectoryPath();
    final stored = File(p.join(directoryPath, saved.fileName));
    expect(await stored.exists(), isTrue);

    await repository.clearAllData();
    expect(await stored.exists(), isFalse);
    expect(await repository.getSelfieRecords(), isEmpty);
  });

  test('备份包含自拍记录表但只存文字，不存照片字节', () async {
    await repository.ensureSingleProfile();
    await repository.saveSelfie(
      photo: await tempPhoto('d.jpg'),
      note: '备份这句话',
    );

    final backup = await repository.exportLocalBackup();
    final content = await File(backup.filePath).readAsString();
    expect(content, contains('selfie_record'));
    expect(content, contains('备份这句话'));
  });
}
