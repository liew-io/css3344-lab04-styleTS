// Checks that the screens fit on a phone and on a desktop-size window
// (a layout overflow makes the test fail).
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:style_ts/add_outfit_sheet.dart';
import 'package:style_ts/aesthetic_screen.dart';
import 'package:style_ts/auth_screen.dart';
import 'package:style_ts/models.dart';
import 'package:style_ts/outfit_view_page.dart';
import 'package:style_ts/theme.dart';

void main() {
  const sizes = {'phone': Size(412, 915), 'desktop': Size(1280, 800)};
  final user = User(1, 'demo@test.com', 'rock_punk');

  Future<void> show(WidgetTester tester, Size size, Widget screen) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(theme: appTheme(AppColors.brand), home: screen),
    );
    await tester.pumpAndSettle();
  }

  for (final entry in sizes.entries) {
    testWidgets('login screen fits on ${entry.key}', (tester) async {
      await show(tester, entry.value, AuthScreen(onLogin: (_) {}));
      expect(find.text('Log in'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('aesthetic picker fits on ${entry.key}', (tester) async {
      await show(
        tester,
        entry.value,
        AestheticPickerScreen(
          user: user,
          onSaved: (_) {},
          onLogout: () {},
          onCancel: () {},
        ),
      );
      expect(find.text('Save my aesthetic'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('new-fit sheet fits on ${entry.key}', (tester) async {
      await show(
        tester,
        entry.value,
        Scaffold(
          body: AddOutfitSheet(user: user, category: 'rock_punk'),
        ),
      );
      expect(find.text('Save outfit'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('outfit viewer fits on ${entry.key}', (tester) async {
      final outfit = Outfit(
        id: 1,
        userId: 1,
        category: 'rock_punk',
        title: 'Friday gig fit',
        notes: 'Leather jacket, band tee, silver chains and Docs',
        image: _tinyPng,
        createdAt: '2026-11-27T15:39:00.000',
      );
      await show(tester, entry.value, OutfitViewPage(outfit: outfit));
      expect(find.text('Friday gig fit'), findsOneWidget);
      expect(find.text('ROCK PUNK · 27 NOV 2026'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}

/// A 1x1 pixel PNG, used as a fake outfit photo.
final _tinyPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);
