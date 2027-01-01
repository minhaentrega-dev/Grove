import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import 'package:grove/l10n/app_localizations.dart';
import 'package:grove/models/grove_models.dart';
import 'package:grove/providers/grove_model.dart';
import 'package:grove/providers/grove_settings.dart';
import 'package:grove/screens/panic_screen.dart';
import 'package:grove/theme/grove_theme.dart';

const _quotesPt = [
  'Um dia de cada vez.',
  'A vontade passa. O arrependimento fica.',
  'Tu não precisa vencer o ano inteiro, só hoje.',
  'Raiz forte não nasce em um dia.',
  'Cada dia limpo é um depósito no teu futuro.',
  'Disciplina é escolher o que tu quer de verdade.',
  'O desconforto de agora é menor que o de recair.',
  'Respira. Tu já sobreviveu a todos os teus piores dias.',
  'Progresso, não perfeição.',
  'A árvore cresce mesmo quando ninguém está olhando.',
  'Hoje tu é mais forte que ontem.',
  'Não negocie com a vontade. Espera ela cansar.',
  'Teu eu do futuro está contando contigo.',
  'Pequenas vitórias diárias viram floresta.',
];

const _quotesEn = [
  'One day at a time.',
  'The craving passes. Regret stays.',
  'You do not have to win the whole year, just today.',
  'Strong roots do not grow in a day.',
  'Every clean day is a deposit in your future.',
  'Discipline is choosing what you truly want.',
  'This discomfort is smaller than relapsing.',
  'Breathe. You survived all your worst days.',
  'Progress, not perfection.',
  'The tree grows even when nobody is watching.',
  'Today you are stronger than yesterday.',
  'Do not negotiate with the craving. Outwait it.',
  'Your future self is counting on you.',
  'Small daily wins become a forest.',
];

String quoteOfDay(BuildContext context) {
  final pt = Localizations.localeOf(context).languageCode == 'pt';
  final quotes = pt ? _quotesPt : _quotesEn;
  final now = DateTime.now();
  final dayOfYear = now.difference(DateTime(now.year)).inDays;
  return quotes[dayOfYear % quotes.length];
}

class QuoteCard extends StatelessWidget {
  const QuoteCard({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<GroveSettings>().theme;
    final l10n = AppLocalizations.of(context);
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.surfaceHigh),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.quoteOfDay.toUpperCase(),
            style: TextStyle(
              fontSize: 10,
              letterSpacing: 2,
              color: theme.textMuted,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            quoteOfDay(context),
            style: TextStyle(
              fontSize: 16,
              fontStyle: FontStyle.italic,
              color: theme.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Panic button + mood + money/goal/stats + heatmap, shown on the
/// habit detail screen.
class HabitExtras extends StatelessWidget {
  final HabitTree habit;
  const HabitExtras({super.key, required this.habit});

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<GroveSettings>().theme;
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final money = NumberFormat.currency(
      locale: locale.startsWith('pt') ? 'pt_BR' : locale,
      symbol: locale.startsWith('pt') ? 'R\$' : '\$',
    ).format(habit.moneySaved);
    final today = DateTime.now();
    final mood = habit.moodFor(today);

    Widget stat(String label, String value) => Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: theme.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11, color: theme.textSecondary),
          ),
        ],
      ),
    );

    return Container(
      margin: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.surfaceHigh),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => PanicScreen(habit: habit)),
            ),
            icon: const Icon(Icons.warning_amber_rounded),
            label: Text(l10n.panicButton),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFC0392B),
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            l10n.moodToday,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: theme.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var i = 1; i <= 5; i++)
                GestureDetector(
                  onTap: () => context.read<GroveModel>().setMood(
                    habit.id,
                    mood == i ? 0 : i,
                  ),
                  child: Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: mood == i
                          ? habit.color.withValues(alpha: 0.25)
                          : theme.surfaceHigh.withValues(alpha: 0.4),
                      border: Border.all(
                        color: mood == i ? habit.color : Colors.transparent,
                        width: 2,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      ['😖', '😕', '😐', '🙂', '😄'][i - 1],
                      style: const TextStyle(fontSize: 24),
                    ),
                  ),
                ),
            ],
          ),
          if (habit.moodByDay.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              l10n.moodChart,
              style: TextStyle(fontSize: 12, color: theme.textSecondary),
            ),
            const SizedBox(height: 8),
            _MoodChart(habit: habit, theme: theme),
          ],
          const SizedBox(height: 18),
          Text(
            l10n.statsTitle,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: theme.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              stat(l10n.moneySaved, habit.dailyCost > 0 ? money : '—'),
              stat(l10n.cleanRatio, '${(habit.cleanRatio * 100).round()}%'),
              stat(l10n.bestStreak, '${habit.peakDays}'),
            ],
          ),
          if (habit.goalDays > 0) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Text(
                    habit.goalReached
                        ? l10n.goalReached
                        : l10n.goalProgress(habit.daysElapsed, habit.goalDays),
                    style: TextStyle(color: theme.textPrimary),
                  ),
                ),
                if (habit.goalReached)
                  const Text('🎉', style: TextStyle(fontSize: 20)),
              ],
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: habit.goalProgress,
              minHeight: 10,
              borderRadius: BorderRadius.circular(6),
              color: habit.color,
              backgroundColor: theme.surfaceHigh,
            ),
          ],
          if (habit.topRelapseWeekday != null) ...[
            const SizedBox(height: 14),
            Text(
              l10n.relapsePattern(
                DateFormat.EEEE(
                  locale,
                ).format(DateTime(2024, 1, habit.topRelapseWeekday!)),
                habit.topRelapseHour ?? 0,
              ),
              style: TextStyle(color: theme.textSecondary, fontSize: 13),
            ),
          ],
          const SizedBox(height: 16),
          Text(
            l10n.yearHeatmap,
            style: TextStyle(fontSize: 12, color: theme.textSecondary),
          ),
          const SizedBox(height: 8),
          _YearHeatmap(habit: habit, theme: theme),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () => showHabitDetailsSheet(context, habit),
            icon: const Icon(Icons.tune_rounded, size: 18),
            label: Text(l10n.editDetails),
          ),
        ],
      ),
    );
  }
}

class _MoodChart extends StatelessWidget {
  final HabitTree habit;
  final GroveTheme theme;
  const _MoodChart({required this.habit, required this.theme});

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    return SizedBox(
      height: 56,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var ago = 13; ago >= 0; ago--)
            Expanded(
              child: Builder(
                builder: (context) {
                  final day = DateTime(
                    today.year,
                    today.month,
                    today.day - ago,
                  );
                  final mood = habit.moodFor(day);
                  return Container(
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    height: mood == null ? 4 : 8 + mood * 9.0,
                    decoration: BoxDecoration(
                      color: mood == null
                          ? theme.surfaceHigh
                          : habit.color.withValues(alpha: 0.35 + mood * 0.13),
                      borderRadius: BorderRadius.circular(3),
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

class _YearHeatmap extends StatelessWidget {
  final HabitTree habit;
  final GroveTheme theme;
  const _YearHeatmap({required this.habit, required this.theme});

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final start = DateTime(today.year, today.month, today.day - 363);
    final relapseDays = habit.relapseDays;
    return LayoutBuilder(
      builder: (context, constraints) {
        const cols = 52;
        const rows = 7;
        final cell = (constraints.maxWidth - (cols - 1) * 2) / cols;
        return SizedBox(
          height: rows * (cell + 2),
          child: GridView.builder(
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: cols,
              mainAxisSpacing: 2,
              crossAxisSpacing: 2,
            ),
            itemCount: cols * rows,
            itemBuilder: (context, i) {
              final col = i % cols;
              final row = i ~/ cols;
              final day = DateTime(
                start.year,
                start.month,
                start.day + col * 7 + row,
              );
              final norm = DateTime(day.year, day.month, day.day);
              final tracked =
                  !norm.isBefore(
                    DateTime(
                      habit.startDate.year,
                      habit.startDate.month,
                      habit.startDate.day,
                    ),
                  ) &&
                  !norm.isAfter(DateTime(today.year, today.month, today.day));
              Color color = theme.surfaceHigh.withValues(alpha: 0.35);
              if (tracked) {
                if (relapseDays.contains(norm)) {
                  color = const Color(0xFFC0392B);
                } else if (habit.mode == HabitMode.checkIn) {
                  color = habit.checkInDays.contains(norm)
                      ? habit.color
                      : theme.surfaceHigh;
                } else {
                  color = habit.color.withValues(alpha: 0.55);
                }
              }
              return Container(
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(2),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

void showHabitDetailsSheet(BuildContext context, HabitTree habit) {
  final l10n = AppLocalizations.of(context);
  final theme = context.read<GroveSettings>().theme;
  final costCtrl = TextEditingController(
    text: habit.dailyCost > 0
        ? habit.dailyCost.toStringAsFixed(2).replaceAll('.', ',')
        : '',
  );
  final goalCtrl = TextEditingController(
    text: habit.goalDays > 0 ? '${habit.goalDays}' : '',
  );
  final motivationCtrl = TextEditingController(text: habit.motivation);
  final nameCtrl = TextEditingController(text: habit.emergencyName);
  final phoneCtrl = TextEditingController(text: habit.emergencyPhone);

  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: theme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        20,
        24,
        24 + MediaQuery.of(ctx).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.editDetails,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: theme.textPrimary,
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: costCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: l10n.dailyCost,
                hintText: l10n.dailyCostHint,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: goalCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: l10n.goalDays,
                hintText: l10n.goalDaysHint,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: motivationCtrl,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: l10n.motivation,
                hintText: l10n.motivationHint,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: nameCtrl,
              decoration: InputDecoration(labelText: l10n.emergencyName),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(labelText: l10n.emergencyPhone),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () {
                final cost =
                    double.tryParse(
                      costCtrl.text.trim().replaceAll(',', '.'),
                    ) ??
                    0;
                final goal = int.tryParse(goalCtrl.text.trim()) ?? 0;
                ctx.read<GroveModel>().updateHabitDetails(
                  habit.id,
                  dailyCost: cost < 0 ? 0 : cost,
                  goalDays: goal < 0 ? 0 : goal,
                  motivation: motivationCtrl.text.trim(),
                  emergencyName: nameCtrl.text.trim(),
                  emergencyPhone: phoneCtrl.text.trim(),
                );
                Navigator.pop(ctx);
              },
              style: FilledButton.styleFrom(
                backgroundColor: habit.color,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(52),
              ),
              child: Text(l10n.save),
            ),
          ],
        ),
      ),
    ),
  );
}
