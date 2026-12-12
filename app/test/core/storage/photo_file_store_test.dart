import 'dart:io';
import 'dart:typed_data';

import 'package:app/src/core/storage/photo_file_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory base;
  late LocalPhotoFileStore store;

  const x = '01jphoto00000000000000000x';
  const y = '01jphoto00000000000000000y';
  const z = '01jphoto00000000000000000z';

  setUp(() async {
    base = await Directory.systemTemp.createTemp('dawa_photos_');
    store = LocalPhotoFileStore(baseDirectory: () async => base);
  });

  tearDown(() => base.delete(recursive: true));

  test(
    'writes <support>/photos/<id>.jpg and answers its path only once it exists',
    () async {
      expect(await store.pathFor(y), isNull);

      await store.write(y, Uint8List.fromList([1, 2, 3]));

      final path = await store.pathFor(y);
      expect(path, p.join(base.path, 'photos', '$y.jpg'));
      expect(await File(path!).readAsBytes(), [1, 2, 3]);
      expect(
        Directory(p.join(base.path, 'photos'))
            .listSync()
            .map((e) => p.basename(e.path)),
        ['$y.jpg'],
      );
    },
  );

  test(
    'deleteAllExcept removes every other file, leftovers included',
    () async {
      for (final id in [x, y, z]) {
        await store.write(id, Uint8List.fromList([0]));
      }
      await File(p.join(base.path, 'photos', '$x.jpg.tmp')).writeAsBytes([0]);

      await store.deleteAllExcept({y});

      expect(
        Directory(p.join(base.path, 'photos'))
            .listSync()
            .map((e) => p.basename(e.path)),
        ['$y.jpg'],
      );
      expect(await store.pathFor(x), isNull);
    },
  );

  test('deleteAllExcept without a folder does nothing', () async {
    await store.deleteAllExcept(const {});
    expect(Directory(p.join(base.path, 'photos')).existsSync(), isFalse);
  });

  test('ids that are not ULIDs are never used as file names', () async {
    expect(PhotoFileStore.isValidId(y), isTrue);
    expect(PhotoFileStore.isValidId('../../../etc/passwd0000000'), isFalse);
    expect(PhotoFileStore.isValidId('short'), isFalse);
    expect(await store.pathFor('../x'), isNull);
    expect(
      () => store.write('../${'a' * 23}', Uint8List(1)),
      throwsArgumentError,
    );
  });
}
