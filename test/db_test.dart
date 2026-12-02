// Database tests run on the PC (no phone needed): sqflite_common_ffi gives
// us a SQLite engine for `flutter test`, and the database lives in memory.
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:style_ts/database.dart';
import 'package:style_ts/models.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi; // use the PC engine in tests

  late AppDatabase store;
  setUp(() async => store = await AppDatabase.open(inMemoryDatabasePath));
  tearDown(() => store.close());

  final photo = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3]);

  test('register, login, wrong password, duplicate email', () async {
    final u = await store.register('Demo@Test.com', 'secret1');
    expect(u.email, 'demo@test.com'); // saved in lower case

    final again = await store.login('demo@test.com', 'secret1');
    expect(again.id, u.id);

    expect(
      () => store.login('demo@test.com', 'wrong'),
      throwsA(isA<AuthException>()),
    );
    expect(
      () => store.register('demo@test.com', 'secret1'),
      throwsA(isA<AuthException>()),
    );
  });

  test('aesthetic is saved and returned on next login', () async {
    final u = await store.register('a@b.com', 'secret1');
    expect(u.aesthetic, isNull);
    await store.setAesthetic(u.id, 'rock_punk');

    final again = await store.login('a@b.com', 'secret1');
    expect(again.aesthetic, 'rock_punk');
  });

  test('outfits are stored per user and category', () async {
    final u1 = await store.register('one@test.com', 'secret1');
    final u2 = await store.register('two@test.com', 'secret1');

    await store.addOutfit(
      userId: u1.id,
      category: 'y2k',
      title: 'A',
      image: photo,
    );
    await store.addOutfit(
      userId: u1.id,
      category: 'grunge',
      title: '',
      image: photo,
    );

    expect((await store.outfits(u1.id)).length, 2);
    final y2k = await store.outfits(u1.id, category: 'y2k');
    expect(y2k.single.title, 'A');
    expect(y2k.single.image, photo); // the BLOB comes back unchanged
    expect((await store.outfits(u2.id)), isEmpty);

    // An empty title becomes "Untitled fit".
    final grunge = await store.outfits(u1.id, category: 'grunge');
    expect(grunge.single.title, 'Untitled fit');

    // Another user cannot delete my outfit.
    await store.deleteOutfit(u2.id, y2k.single.id);
    expect((await store.outfits(u1.id)).length, 2);
    await store.deleteOutfit(u1.id, y2k.single.id);
    expect((await store.outfits(u1.id)).length, 1);
  });
}
