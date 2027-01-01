import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove/l10n/app_localizations.dart';
import 'package:grove/models/grove_models.dart';
import 'package:grove/providers/grove_model.dart';
import 'package:grove/providers/grove_settings.dart';
import 'package:grove/screens/home_screen.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _cryptoChannel = MethodChannel('com.grove.app/crypto');
const _widgetChannel = MethodChannel('com.grove.app/widgets');

/// Simulates the Android Keystore channel: encrypt wraps, decrypt unwraps,
/// values containing CORRUPT fail to decrypt.
void _mockPlatformChannels() {
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(_cryptoChannel, (call) async {
    final text = (call.arguments as Map)['text'] as String;
    return switch (call.method) {
      'encrypt' => 'v3:testiv:${base64Encode(utf8.encode(text))}',
      'decrypt' =>
        text.contains('CORRUPT')
            ? null
            : utf8.decode(base64Decode(text.split(':').last)),
      _ => null,
    };
  });
  messenger.setMockMethodCallHandler(_widgetChannel, (call) async => null);
}

HabitTree _habit({
  String id = 'habit_1',
  String name = 'Álcool',
  HabitMode mode = HabitMode.abstain,
  DateTime? start,
  Set<DateTime>? checkInDays,
}) {
  final now = DateTime.now();
  return HabitTree(
    id: id,
    name: name,
    color: const Color(0xFF4E8B5F),
    startDate: start ?? now.subtract(const Duration(days: 40)),
    lastReset: start ?? now.subtract(const Duration(days: 40)),
    mode: mode,
    checkInDays: checkInDays,
    geneticSeed: 42,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(_mockPlatformChannels);

  group('HabitTree model', () {
    test('stage boundaries', () {
      expect(stageFromDays(0), GrowthStage.seed);
      expect(stageFromDays(1), GrowthStage.seed);
      expect(stageFromDays(2), GrowthStage.sprout);
      expect(stageFromDays(7), GrowthStage.sprout);
      expect(stageFromDays(8), GrowthStage.sapling);
      expect(stageFromDays(30), GrowthStage.sapling);
      expect(stageFromDays(31), GrowthStage.youngTree);
      expect(stageFromDays(90), GrowthStage.youngTree);
      expect(stageFromDays(91), GrowthStage.groveTree);
    });

    test('JSON roundtrip keeps relapses, notes and check-ins', () {
      final today = DateTime.now();
      final day = DateTime(today.year, today.month, today.day);
      final habit = HabitTree(
        id: 'habit_x',
        name: 'Cigarro',
        color: const Color(0xFF123456),
        startDate: day.subtract(const Duration(days: 10)),
        lastReset: day.subtract(const Duration(days: 3)),
        relapses: [RelapseEvent(timestamp: day, reason: 'festa', peakDays: 7)],
        mode: HabitMode.checkIn,
        checkInDays: {day},
        checkInNotes: {day: 'foi difícil'},
        geneticSeed: 7,
      );
      final restored = HabitTree.fromJson(habit.toJson());
      expect(restored.name, 'Cigarro');
      expect(restored.mode, HabitMode.checkIn);
      expect(restored.relapses.single.reason, 'festa');
      expect(restored.relapses.single.peakDays, 7);
      expect(restored.checkInDays, contains(day));
      expect(restored.checkInNoteFor(day), 'foi difícil');
      expect(restored.geneticSeed, 7);
    });

    test('check-in streak counts consecutive days ending today', () {
      final today = DateTime.now();
      DateTime d(int ago) => DateTime(today.year, today.month, today.day - ago);
      final habit = _habit(
        mode: HabitMode.checkIn,
        checkInDays: {d(0), d(1), d(2), d(4)},
      );
      expect(habit.checkInStreak, 3);
      expect(habit.checkedInToday, isTrue);
      expect(habit.peakDays, greaterThanOrEqualTo(3));
    });

    test('abstain days elapsed and stage', () {
      final habit = _habit();
      expect(habit.daysElapsed, 40);
      expect(habit.stage, GrowthStage.youngTree);
      expect(habit.stageProgress, inInclusiveRange(0.0, 1.0));
    });
  });

  group('GroveModel storage', () {
    test('legacy plaintext migrates to encrypted on init', () async {
      final habit = _habit();
      SharedPreferences.setMockInitialValues({
        'grove_v2_ids': [habit.id],
        habit.id: habit.toJson(),
      });
      final model = GroveModel();
      await model.init();
      expect(model.habits.single.name, 'Álcool');
      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.getString(habit.id)!;
      expect(stored.startsWith('v3:'), isTrue);
      expect(stored.contains('Álcool'), isFalse);
      model.dispose();
    });

    test('add + toggle check-in persist encrypted and reload', () async {
      SharedPreferences.setMockInitialValues({});
      final model = GroveModel();
      await model.init();
      model.addHabit(
        name: 'Academia',
        color: const Color(0xFF00AA00),
        mode: HabitMode.checkIn,
      );
      await Future<void>.delayed(Duration.zero);
      final id = model.habits.single.id;
      model.toggleCheckIn(id);
      await Future<void>.delayed(Duration.zero);
      expect(model.habits.single.checkedInToday, isTrue);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(id)!.startsWith('v3:'), isTrue);

      final reloaded = GroveModel();
      await reloaded.init();
      expect(reloaded.habits.single.name, 'Academia');
      expect(reloaded.habits.single.checkedInToday, isTrue);
      model.dispose();
      reloaded.dispose();
    });

    test('unreadable storage is never overwritten', () async {
      SharedPreferences.setMockInitialValues({
        'grove_v2_ids': ['habit_bad'],
        'habit_bad': 'v3:iv:CORRUPT',
      });
      final model = GroveModel();
      await model.init();
      expect(model.habits, isEmpty);
      model.addHabit(name: 'Novo', color: const Color(0xFF000000));
      await Future<void>.delayed(Duration.zero);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('habit_bad'), 'v3:iv:CORRUPT');
      expect(prefs.getStringList('grove_v2_ids'), ['habit_bad']);
      model.dispose();
    });

    test('export/import roundtrip and invalid import rejected', () async {
      SharedPreferences.setMockInitialValues({});
      final model = GroveModel();
      await model.init();
      model.addHabit(name: 'Álcool', color: const Color(0xFF4E8B5F));
      await Future<void>.delayed(Duration.zero);
      final exported = model.exportJson();
      expect(exported.contains('Álcool'), isTrue);

      final other = GroveModel();
      await other.init();
      expect(await other.importFromJson(exported), isTrue);
      expect(other.habits.single.name, 'Álcool');
      expect(await other.importFromJson('not json'), isFalse);
      expect(await other.importFromJson('{"trees":[]}'), isFalse);
      model.dispose();
      other.dispose();
    });

    test('delete habit removes it from storage', () async {
      final habit = _habit();
      SharedPreferences.setMockInitialValues({
        'grove_v2_ids': [habit.id],
        habit.id: habit.toJson(),
      });
      final model = GroveModel();
      await model.init();
      model.deleteHabit(habit.id);
      await Future<void>.delayed(Duration.zero);
      final prefs = await SharedPreferences.getInstance();
      expect(model.habits, isEmpty);
      expect(prefs.getString(habit.id), isNull);
      expect(prefs.getStringList('grove_v2_ids'), isEmpty);
      model.dispose();
    });
  });

  group('Portuguese localization', () {
    test('pt strings are translated, including backup dialog', () async {
      final pt = await AppLocalizations.delegate.load(const Locale('pt'));
      expect(pt.stageSeed, 'Semente');
      expect(pt.backupPasswordTitle, 'Senha do backup');
      expect(pt.backupEncrypt, 'Criptografar');
      expect(pt.cancel, 'Cancelar');
      expect(pt.unlockGrove, 'Desbloquear Grove');
      final en = await AppLocalizations.delegate.load(const Locale('en'));
      expect(en.backupPasswordTitle, 'Backup password');
    });
  });

  group('Home screen (PT)', () {
    Future<void> pumpHome(WidgetTester tester, GroveModel model) async {
      final settings = GroveSettings();
      await settings.init(null, null);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: settings),
            ChangeNotifierProvider.value(value: model),
          ],
          child: const MaterialApp(
            locale: Locale('pt'),
            supportedLocales: [Locale('en'), Locale('pt')],
            localizationsDelegates: [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: GroveHomeScreen(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }

    testWidgets('empty state renders in Portuguese', (tester) async {
      SharedPreferences.setMockInitialValues({'onboarding_done': true});
      final model = GroveModel();
      await model.init();
      await pumpHome(tester, model);
      expect(find.byType(GroveHomeScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
      model.dispose();
    });

    testWidgets('habit card renders with Portuguese stage', (tester) async {
      final habit = _habit();
      SharedPreferences.setMockInitialValues({
        'onboarding_done': true,
        'grove_v2_ids': [habit.id],
        habit.id: habit.toJson(),
      });
      final model = GroveModel();
      await model.init();
      await pumpHome(tester, model);
      expect(find.text('Álcool'), findsWidgets);
      expect(tester.takeException(), isNull);
      model.dispose();
    });
  });
}
