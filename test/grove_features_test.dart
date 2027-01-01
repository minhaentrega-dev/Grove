import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove/l10n/app_localizations.dart';
import 'package:grove/models/grove_models.dart';
import 'package:grove/providers/grove_model.dart';
import 'package:grove/providers/grove_settings.dart';
import 'package:grove/screens/panic_screen.dart';
import 'package:grove/widgets/habit_extras.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  HabitTree habit({double cost = 25, int goal = 90}) {
    final now = DateTime.now();
    return HabitTree(
      id: 'habit_1',
      name: 'Álcool',
      color: const Color(0xFF4E8B5F),
      startDate: now.subtract(const Duration(days: 40)),
      lastReset: now.subtract(const Duration(days: 40)),
      dailyCost: cost,
      goalDays: goal,
      motivation: 'Pela minha família',
      emergencyName: 'Maria',
      emergencyPhone: '79999999999',
      relapses: [
        RelapseEvent(
          timestamp: DateTime(2026, 12, 25, 22), // Friday 22h
          reason: 'festa',
          peakDays: 10,
        ),
        RelapseEvent(
          timestamp: DateTime(2026, 12, 18, 22), // Friday 22h
          reason: 'festa',
          peakDays: 5,
        ),
      ],
      geneticSeed: 1,
    );
  }

  group('new habit fields', () {
    test('money saved, goal progress and clean ratio', () {
      final h = habit();
      expect(h.moneySaved, 25 * 40);
      expect(h.goalProgress, closeTo(40 / 90, 0.001));
      expect(h.goalReached, isFalse);
      expect(habit(goal: 30).goalReached, isTrue);
      expect(h.cleanRatio, closeTo(39 / 41, 0.01));
    });

    test('relapse pattern weekday/hour', () {
      final h = habit();
      expect(h.topRelapseWeekday, DateTime.friday);
      expect(h.topRelapseHour, 22);
    });

    test('fields survive JSON roundtrip; old JSON still loads', () {
      final h = habit().copyWith(moodByDay: {DateTime(2027, 1, 1): 4});
      final restored = HabitTree.fromJson(h.toJson());
      expect(restored.dailyCost, 25);
      expect(restored.goalDays, 90);
      expect(restored.motivation, 'Pela minha família');
      expect(restored.emergencyPhone, '79999999999');
      expect(restored.moodFor(DateTime(2027, 1, 1)), 4);

      final old = HabitTree.fromMap({
        'id': 'habit_old',
        'name': 'Old',
        'color': 0xFF4E8B5F,
        'startDate': '2026-01-01T00:00:00.000',
        'lastReset': '2026-01-01T00:00:00.000',
      });
      expect(old.dailyCost, 0);
      expect(old.moodByDay, isEmpty);
    });

    test('setMood and updateHabitDetails persist', () async {
      SharedPreferences.setMockInitialValues({});
      const crypto = MethodChannel('com.grove.app/crypto');
      const widgets = MethodChannel('com.grove.app/widgets');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(crypto, (call) async {
        final text = (call.arguments as Map)['text'] as String;
        return call.method == 'encrypt' ? 'v3:iv:$text' : text.substring(6);
      });
      messenger.setMockMethodCallHandler(widgets, (call) async => null);

      final model = GroveModel();
      await model.init();
      model.addHabit(name: 'Álcool', color: const Color(0xFF4E8B5F));
      await Future<void>.delayed(Duration.zero);
      final id = model.habits.single.id;
      model.setMood(id, 5);
      model.updateHabitDetails(id, dailyCost: 30, goalDays: 60);
      await Future<void>.delayed(Duration.zero);
      expect(model.habits.single.moodFor(DateTime.now()), 5);
      expect(model.habits.single.dailyCost, 30);
      expect(model.habits.single.goalDays, 60);
      model.dispose();
    });
  });

  group('panic screen', () {
    testWidgets('shows countdown, why and locks on start', (tester) async {
      final calls = <String>[];
      const widgets = MethodChannel('com.grove.app/widgets');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(widgets, (call) async {
            calls.add(call.method);
            return true;
          });
      SharedPreferences.setMockInitialValues({});
      final settings = GroveSettings();
      await settings.init(null, null);

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: settings,
          child: MaterialApp(
            locale: const Locale('pt'),
            supportedLocales: const [Locale('en'), Locale('pt')],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: PanicScreen(habit: habit()),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Tô com vontade'), findsOneWidget);
      expect(find.text('Pela minha família'), findsOneWidget);
      expect(find.text('10:00'), findsOneWidget);

      await tester.ensureVisible(find.text('Tô com vontade'));
      await tester.pump();
      await tester.tap(find.text('Tô com vontade'));
      await tester.pump();
      expect(calls, contains('startPanicLock'));
      expect(find.text('CVV 188 (grátis, 24h)'), findsOneWidget);
      expect(find.text('Ligar pra Maria'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Exit early via long press unlocks.
      await tester.ensureVisible(find.text('Segure pra sair antes'));
      await tester.pump();
      await tester.longPress(find.text('Segure pra sair antes'));
      await tester.pump();
      expect(calls, contains('stopPanicLock'));
    });

    testWidgets('habit extras render stats in PT', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final settings = GroveSettings();
      await settings.init(null, null);
      final model = GroveModel();
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: settings),
            ChangeNotifierProvider.value(value: model),
          ],
          child: MaterialApp(
            locale: const Locale('pt'),
            supportedLocales: const [Locale('en'), Locale('pt')],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: Scaffold(
              body: SingleChildScrollView(child: HabitExtras(habit: habit())),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Tô com vontade'), findsOneWidget);
      expect(find.text('Como tu tá hoje?'), findsOneWidget);
      expect(find.textContaining('1.000'), findsWidgets); // R$ 1.000,00
      expect(tester.takeException(), isNull);
      model.dispose();
    });
  });
}
