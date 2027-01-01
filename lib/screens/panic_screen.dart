import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:grove/l10n/app_localizations.dart';
import 'package:grove/models/grove_models.dart';
import 'package:grove/providers/grove_settings.dart';

/// "I'm craving" mode: pins the phone to this screen (Android lock
/// task — no Home, Recents, notification shade or quick settings),
/// shows a countdown and guided breathing until the craving passes.
class PanicScreen extends StatefulWidget {
  final HabitTree habit;
  const PanicScreen({super.key, required this.habit});

  @override
  State<PanicScreen> createState() => _PanicScreenState();
}

class _PanicScreenState extends State<PanicScreen>
    with SingleTickerProviderStateMixin {
  static const _channel = MethodChannel('com.grove.app/widgets');
  static const _options = [5, 10, 15];

  int _minutes = 10;
  int _secondsLeft = 10 * 60;
  bool _running = false;
  bool _finished = false;
  Timer? _timer;
  late final AnimationController _breath;

  @override
  void initState() {
    super.initState();
    _breath = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat(reverse: true);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _breath.dispose();
    _unlock();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  Future<void> _lock() async {
    try {
      await _channel.invokeMethod<bool>('startPanicLock');
    } catch (_) {
      // Web/desktop: countdown still works without pinning.
    }
  }

  Future<void> _unlock() async {
    try {
      await _channel.invokeMethod<void>('stopPanicLock');
    } catch (_) {}
  }

  void _start() {
    setState(() {
      _running = true;
      _finished = false;
      _secondsLeft = _minutes * 60;
    });
    _lock();
    HapticFeedback.heavyImpact();
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() => _secondsLeft--);
      if (_secondsLeft <= 0) {
        t.cancel();
        _unlock();
        HapticFeedback.heavyImpact();
        setState(() {
          _running = false;
          _finished = true;
        });
      }
    });
  }

  void _exitEarly() {
    _timer?.cancel();
    _unlock();
    Navigator.of(context).pop();
  }

  String get _clock {
    final m = (_secondsLeft ~/ 60).toString().padLeft(2, '0');
    final s = (_secondsLeft % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Future<void> _call(String number) async {
    final uri = Uri(scheme: 'tel', path: number);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<GroveSettings>().theme;
    final l10n = AppLocalizations.of(context);
    final habit = widget.habit;

    return PopScope(
      canPop: !_running,
      child: Scaffold(
        backgroundColor: theme.bg,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      const SizedBox(height: 28),
                      Text(
                        _finished ? l10n.panicDoneTitle : l10n.panicTitle,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          color: theme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _finished ? l10n.panicDoneBody : l10n.panicBody,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: theme.textSecondary,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Chip(
                        avatar: Icon(
                          Icons.forest_rounded,
                          size: 16,
                          color: habit.color,
                        ),
                        label: Text(l10n.panicStreak(habit.daysElapsed)),
                      ),
                      const SizedBox(height: 28),
                      AnimatedBuilder(
                        animation: _breath,
                        builder: (context, _) {
                          final scale = 0.75 + _breath.value * 0.45;
                          final breathingIn =
                              _breath.status == AnimationStatus.forward;
                          return Column(
                            children: [
                              Transform.scale(
                                scale: scale,
                                child: Container(
                                  width: 150,
                                  height: 150,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: habit.color.withValues(alpha: 0.18),
                                    border: Border.all(
                                      color: habit.color.withValues(alpha: 0.6),
                                      width: 2,
                                    ),
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    _running || _finished
                                        ? _clock
                                        : '$_minutes:00',
                                    style: TextStyle(
                                      fontSize: 34,
                                      fontWeight: FontWeight.w800,
                                      color: theme.textPrimary,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 14),
                              Text(
                                breathingIn
                                    ? l10n.panicBreatheIn
                                    : l10n.panicBreatheOut,
                                style: TextStyle(
                                  color: theme.textSecondary,
                                  letterSpacing: 2,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 28),
                      if (habit.motivation.trim().isNotEmpty) ...[
                        Text(
                          l10n.panicYourWhy.toUpperCase(),
                          style: TextStyle(
                            fontSize: 10,
                            letterSpacing: 2,
                            color: theme.textMuted,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          habit.motivation,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 17,
                            fontStyle: FontStyle.italic,
                            color: theme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 20),
                      ],
                      if (!_running && !_finished) ...[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              '${l10n.panicMinutes}: ',
                              style: TextStyle(color: theme.textSecondary),
                            ),
                            for (final m in _options)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                                child: ChoiceChip(
                                  label: Text('${m}min'),
                                  selected: _minutes == m,
                                  onSelected: (_) => setState(() {
                                    _minutes = m;
                                    _secondsLeft = m * 60;
                                  }),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          l10n.panicLockNote,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: theme.textMuted,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: _start,
                          icon: const Icon(Icons.lock_rounded),
                          label: Text(l10n.panicButton),
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFFC0392B),
                            foregroundColor: Colors.white,
                            minimumSize: const Size.fromHeight(56),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: Text(l10n.cancel),
                        ),
                      ],
                      if (_running) ...[
                        if (habit.emergencyPhone.trim().isNotEmpty)
                          OutlinedButton.icon(
                            onPressed: () => _call(habit.emergencyPhone),
                            icon: const Icon(Icons.call_rounded),
                            label: Text(
                              l10n.panicCallContact(
                                habit.emergencyName.trim().isEmpty
                                    ? habit.emergencyPhone
                                    : habit.emergencyName,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(50),
                            ),
                          ),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed: () => _call('188'),
                          icon: const Icon(Icons.support_agent_rounded),
                          label: Text(l10n.panicCallCvv),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(50),
                          ),
                        ),
                        const SizedBox(height: 18),
                        GestureDetector(
                          onLongPress: _exitEarly,
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Text(
                              l10n.panicHoldToExit,
                              style: TextStyle(
                                color: theme.textMuted,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                      ],
                      if (_finished)
                        FilledButton.icon(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.forest_rounded),
                          label: Text(l10n.startGrowing),
                          style: FilledButton.styleFrom(
                            backgroundColor: habit.color,
                            foregroundColor: Colors.white,
                            minimumSize: const Size.fromHeight(56),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                        ),
                      const SizedBox(height: 28),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
