import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:path_provider/path_provider.dart';
import 'account_screen.dart';
import 'auth_store.dart';
import 'background_downloads.dart';
import 'chapter_list.dart';
import 'cloud_sync.dart';
import 'celebrations.dart';
import 'design.dart';
import 'habit_store.dart';
import 'habit_sync.dart';
import 'progress_screen.dart';
import 'reading_reminders.dart';
import 'library_store.dart';
import 'models.dart';
import 'motion.dart';
import 'reader_api.dart';
import 'reader_screen.dart';
import 'state_store.dart';
import 'storage_usage.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  FlutterForegroundTask.initCommunicationPort();
  runApp(const LotmApp());
}

class LotmApp extends StatelessWidget {
  const LotmApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'LOTM Reader',
    debugShowCheckedModeBanner: false,
    theme: readerTheme(),
    home: const LibraryHome(),
  );
}

class LibraryHome extends StatefulWidget {
  const LibraryHome({super.key, this.supportDirectory});
  final Directory? supportDirectory;
  @override
  State<LibraryHome> createState() => _LibraryHomeState();
}

class _LibraryHomeState extends State<LibraryHome> with WidgetsBindingObserver {
  LibraryStore? library;
  StateStore? reading;
  BackgroundDownloads? downloads;
  AuthStore? auth;
  CloudSync? sync;
  HabitStore? habits;
  HabitSync? habitSync;
  ReadingReminders? reminders;
  String? error;
  int tab = 0;
  bool? notificationsAllowed;
  StorageUsage usage = const StorageUsage();
  Timer? _storageTimer;
  bool _measuring = false;
  String? _lastAccount;
  static const files = MethodChannel('dev.lotm.reader/documents');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    rewardDialogsOpen.addListener(_rewardDialogsChanged);
    _initialize();
  }

  Future<void> _initialize() async {
    try {
      final dir =
          widget.supportDirectory ?? await getApplicationSupportDirectory();
      final state = StateStore(File('${dir.path}/reading-state.json'));
      await state.load();
      final books = LibraryStore(
        Directory('${dir.path}/library'),
        parseCatalog(await rootBundle.loadString('assets/meta.json')),
      );
      await books.initialize();
      final tasks = BackgroundDownloads(books);
      await tasks.initialize();
      final account = AuthStore(ReaderApi());
      await account.initialize();
      final cloud = CloudSync(
        account,
        state,
        File('${dir.path}/reading-sync.json'),
      );
      await cloud.initialize();
      final habitFile = File('${dir.path}/habits.json');
      final habitStore = HabitStore(habitFile);
      await habitStore.load();
      // Signed in, habits switch to the account's file and merge with the
      // website's record, so streaks and XP match the web reader.
      final habitSyncer = HabitSync(account, habitStore, dir);
      await habitSyncer.initialize();
      final reminderService = ReadingReminders();
      unawaited(reminderService.sync(habitStore));
      final allowed = await reminderService.notificationsAllowed();
      if (!mounted) {
        tasks.dispose();
        cloud.dispose();
        habitSyncer.dispose();
        account.api.dispose();
        account.dispose();
        habitStore.dispose();
        books.dispose();
        state.dispose();
        return;
      }
      library = books;
      reading = state;
      downloads = tasks;
      auth = account;
      sync = cloud;
      habits = habitStore;
      habitSync = habitSyncer;
      reminders = reminderService;
      notificationsAllowed = allowed;
      _lastAccount = account.userId;
      books.addListener(_refresh);
      state.addListener(_refresh);
      tasks.addListener(_refresh);
      account.addListener(_accountChanged);
      cloud.addListener(_refresh);
      habitSyncer.addListener(_refresh);
      habitStore.addListener(_habitChanged);
      setState(() {});
      // Freezes spent while the app was closed are announced now.
      _habitChanged();
      await _measure();
      if (!mounted) return;
      _storageTimer = Timer.periodic(const Duration(seconds: 6), (_) {
        if (downloads?.busy == true) _measure();
      });
      unawaited(account.refresh());
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    }
  }

  void _accountChanged() {
    if (_lastAccount != auth!.userId) {
      _lastAccount = auth!.userId;
      unawaited(sync!.activate());
      unawaited(habitSync?.activate());
    }
    _refresh();
  }

  /// Habit activity records land here: surface celebrations in the UI and
  /// re-schedule reminders (today's reminder disappears once the goal is
  /// met). Cheap when nothing was celebrated.
  void _habitChanged() {
    final store = habits;
    if (store == null) return;
    final celebrations = store.consumeCelebrations();
    if (celebrations.isNotEmpty) {
      _notifyCelebrations(celebrations);
      unawaited(reminders?.postCelebrations(store, celebrations));
      unawaited(reminders?.sync(store));
    }
    _refresh();
  }

  /// Big moments (streak milestones and rescues) wait for the reader to
  /// close, then get a full celebration dialog on the home screen.
  final List<String> _pendingMilestones = [];

  void _notifyCelebrations(List<String> celebrations) {
    final parts = <String>[];
    for (final event in celebrations) {
      if (event == 'goal') {
        parts.add('Daily goal complete · mystery chest unlocked');
      } else if (event == 'quests') {
        parts.add('All daily quests done · +$questBonusXp XP');
      } else if (event.startsWith('streak-extended:')) {
        final n = int.tryParse(event.substring('streak-extended:'.length));
        if (n != null) {
          parts.add(n == 1 ? 'Streak started 🔥' : '$n-day streak 🔥');
        }
      } else if (event.startsWith('streak:') || event.startsWith('repaired:')) {
        _pendingMilestones.add(event);
      } else if (event.startsWith('freeze-used:')) {
        final n = int.tryParse(event.substring('freeze-used:'.length)) ?? 1;
        parts.add(
          n == 1
              ? 'A streak freeze covered your missed day'
              : '$n streak freezes covered your missed days',
        );
      } else if (event == 'freeze-earned') {
        parts.add('Streak freeze earned');
      } else if (event.startsWith('level:') ||
          event.startsWith('sequence:') ||
          event.startsWith('achievement:')) {
        _pendingMilestones.add(event);
      } else if (event == 'focus') {
        parts.add('Focus reached · +$focusBonusPct% XP this session');
      } else if (event.startsWith('weekly-ready:')) {
        final i = int.tryParse(event.substring('weekly-ready:'.length));
        if (i != null && i >= 0 && i < weeklyTiers.length) {
          parts.add('${weeklyTiers[i].name} weekly reward ready to claim');
        }
      }
    }
    if (parts.isNotEmpty) _notice(parts.join(' · '));
    if (_pendingMilestones.isNotEmpty &&
        !_reading &&
        rewardDialogsOpen.value == 0) {
      _showMilestones();
    }
  }

  bool _reading = false;

  bool _showingMilestones = false;

  /// Shows queued big moments one dialog at a time: streak milestones and
  /// rescues first, then the highest level reached (with any Sequence
  /// advance), then every newly unlocked achievement together.
  Future<void> _showMilestones() async {
    if (_showingMilestones) return;
    _showingMilestones = true;
    try {
      while (_pendingMilestones.isNotEmpty && mounted) {
        final batch = List<String>.from(_pendingMilestones);
        _pendingMilestones.clear();
        for (final event in batch) {
          if (!event.startsWith('streak:') && !event.startsWith('repaired:')) {
            continue;
          }
          final days = int.tryParse(event.substring(event.indexOf(':') + 1));
          if (days == null || !mounted) continue;
          await showDialog<void>(
            context: context,
            builder: (context) => StreakCelebrationDialog(
              days: days,
              repaired: event.startsWith('repaired:'),
            ),
          );
        }
        int? level;
        int? sequence;
        final unlocked = <Achievement>[];
        for (final event in batch) {
          final value = event.substring(event.indexOf(':') + 1);
          if (event.startsWith('level:')) {
            final n = int.tryParse(value);
            if (n != null && (level == null || n > level)) level = n;
          } else if (event.startsWith('sequence:')) {
            final n = int.tryParse(value);
            if (n != null && (sequence == null || n < sequence)) sequence = n;
          } else if (event.startsWith('achievement:')) {
            final a = achievementById(value);
            if (a != null) unlocked.add(a);
          }
        }
        if (level != null && mounted) {
          HapticFeedback.mediumImpact();
          await showDialog<void>(
            context: context,
            builder: (context) =>
                LevelUpDialog(level: level!, sequence: sequence),
          );
        }
        if (unlocked.isNotEmpty && mounted) {
          await showDialog<void>(
            context: context,
            builder: (context) => AchievementsDialog(unlocked: unlocked),
          );
        }
      }
    } finally {
      _showingMilestones = false;
    }
  }

  void _rewardDialogsChanged() {
    if (rewardDialogsOpen.value == 0 &&
        _pendingMilestones.isNotEmpty &&
        !_reading) {
      unawaited(_showMilestones());
    }
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  void _notice(String message) {
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _measure() async {
    if (_measuring || library == null) return;
    _measuring = true;
    try {
      final next = await StorageUsage.measure(library!.root);
      if (mounted) setState(() => usage = next);
    } catch (_) {
      /* A later refresh retries while checkpoints are being written. */
    } finally {
      _measuring = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      downloads?.refresh();
      _measure();
      auth?.refresh();
      sync?.synchronize();
      habitSync?.synchronize();
      final store = habits;
      if (store != null) unawaited(reminders?.sync(store));
      reminders?.notificationsAllowed().then((allowed) {
        if (mounted && notificationsAllowed != allowed) {
          setState(() => notificationsAllowed = allowed);
        }
      });
    }
  }

  Future<void> _open(Edition edition, Chapter chapter) async {
    HapticFeedback.selectionClick();
    _reading = true;
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ReaderScreen(
          library: library!,
          state: reading!,
          edition: edition,
          chapter: chapter,
          sync: sync,
          habits: habits,
        ),
      ),
    );
    _reading = false;
    _refresh();
    if (_pendingMilestones.isNotEmpty) unawaited(_showMilestones());
  }

  void _readEdition(Edition e) {
    final progress = reading!.progress[e.key];
    final slug = progress is Map ? progress['slug'] as int : 1;
    _open(e, e.chapter(slug) ?? e.chapters.first);
  }

  Future<void> _download(List<Edition> editions) async {
    try {
      HapticFeedback.lightImpact();
      await downloads!.start(editions);
      if (!downloads!.notificationsAllowed) {
        _notice(
          'Downloads will continue in the background. Enable notifications in Android settings to receive completion alerts.',
        );
      }
    } catch (e) {
      _notice('$e');
    }
  }

  void _all() {
    setState(() => tab = 3);
    _download(library!.editions);
  }

  Future<void> _verify(Edition e) async {
    try {
      _notice(
        await library!.verify(e)
            ? 'All downloaded files verified.'
            : 'This edition needs repair. Tap Resume.',
      );
    } catch (error) {
      _notice('Verification failed: $error');
    }
  }

  Future<void> _remove(Edition e) async {
    if (downloads!.busy) return;
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Remove downloaded edition?',
          style: serifStyle(fontSize: 22, fontWeight: FontWeight.w600),
        ),
        content: Text(
          '${e.title}\n${e.language}\n\nYour progress, bookmarks, and notes will be kept. You can still read online.',
          style: const TextStyle(color: muted, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (yes == true) {
      await library!.remove(e);
      await _measure();
    }
  }

  Future<void> _export() async {
    try {
      final result = await files.invokeMethod<bool>('export', {
        'text': jsonEncode(reading!.data),
        'name': 'lotm-reading-backup.json',
      });
      if (result == true) _notice('Reading backup saved.');
    } catch (e) {
      _notice('Unable to save backup: $e');
    }
  }

  Future<void> _import() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Restore reading backup?',
          style: serifStyle(fontSize: 22, fontWeight: FontWeight.w600),
        ),
        content: const Text(
          'The selected backup will replace your progress, bookmarks, notes, and reader settings. Your account login and downloads stay on this phone.',
          style: TextStyle(color: muted, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Choose backup'),
          ),
        ],
      ),
    );
    if (yes != true) return;
    try {
      final text = await files.invokeMethod<String>('import');
      if (text != null) {
        await reading!.import(text);
        await reading!.switchProfile(auth!.userId ?? 'anonymous');
        _notice('Reading backup restored.');
      }
    } catch (e) {
      _notice('Unable to restore backup: $e');
    }
  }

  void _account() => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => AccountScreen(auth: auth!, sync: sync!),
    ),
  );

  static String _formatTime(String value) {
    final parts = value.split(':');
    final h = int.tryParse(parts.first) ?? 20;
    final m = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
    final period = h >= 12 ? 'PM' : 'AM';
    final hour12 = h % 12 == 0 ? 12 : h % 12;
    return '$hour12:${m.toString().padLeft(2, '0')} $period';
  }

  static String _formatBookmarkDate(num? ms) {
    if (ms == null || ms <= 0) return '';
    final d = DateTime.fromMillisecondsSinceEpoch(ms.toInt());
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${months[d.month - 1]} ${d.day}, ${d.year}';
  }

  Future<void> _setGoal(String goal) async {
    await habits?.setGoal(goal);
    if (habits != null) await reminders?.sync(habits!);
  }

  Future<void> _setReminders(bool enabled) async {
    await habits?.setRemindersEnabled(enabled);
    if (habits == null) return;
    if (enabled) {
      final allowed = await reminders?.requestPermission() ?? true;
      if (mounted) setState(() => notificationsAllowed = allowed);
      if (!allowed && mounted) {
        _notice(
          'Enable notifications in Android settings to receive reminders.',
        );
      }
    }
    await reminders?.sync(habits!);
  }

  Future<void> _setWinBack(bool enabled) async {
    await habits?.setWinBackEnabled(enabled);
    if (habits != null) await reminders?.sync(habits!);
  }

  Future<void> _chooseReminderTime() async {
    final current = habits?.reminderTime ?? defaultReminderTime;
    final parts = current.split(':');
    final initial = TimeOfDay(
      hour: int.tryParse(parts.first) ?? 20,
      minute: parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0,
    );
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
      helpText: 'Daily reading reminder',
    );
    if (picked == null) return;
    final value =
        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    await habits?.setReminderTime(value);
    if (habits != null) await reminders?.sync(habits!);
  }

  Future<void> _requestNotificationPermission() async {
    final allowed = await reminders?.requestPermission() ?? true;
    if (mounted) setState(() => notificationsAllowed = allowed);
    if (allowed && habits != null) {
      await reminders?.sync(habits!);
    } else if (mounted) {
      _notice(
        'Notifications are still blocked. Enable them in Android settings.',
      );
    }
  }

  ({Edition edition, Chapter chapter, double ratio, int updatedAt})?
  _mostRecentReading() {
    ({Edition edition, Chapter chapter, double ratio, int updatedAt})? best;
    for (final e in library!.editions) {
      final p = reading!.progress[e.key];
      if (p is! Map) continue;
      final slug = p['slug'];
      if (slug is! int) continue;
      final chapter = e.chapter(slug);
      if (chapter == null) continue;
      final updatedAt = (p['updatedAt'] as num?)?.toInt() ?? 0;
      final ratio = ((p['scrollRatio'] as num?) ?? 0).toDouble().clamp(
        0.0,
        1.0,
      );
      if (best == null || updatedAt > best.updatedAt) {
        best = (
          edition: e,
          chapter: chapter,
          ratio: ratio,
          updatedAt: updatedAt,
        );
      }
    }
    return best;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    rewardDialogsOpen.removeListener(_rewardDialogsChanged);
    _storageTimer?.cancel();
    library?.removeListener(_refresh);
    reading?.removeListener(_refresh);
    downloads?.removeListener(_refresh);
    auth?.removeListener(_accountChanged);
    sync?.removeListener(_refresh);
    habitSync?.removeListener(_refresh);
    habits?.removeListener(_habitChanged);
    downloads?.dispose();
    sync?.dispose();
    habitSync?.dispose();
    habits?.dispose();
    auth?.api.dispose();
    auth?.dispose();
    library?.dispose();
    reading?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (library == null) {
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 92,
                  height: 92,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        gold.withValues(alpha: .16),
                        gold.withValues(alpha: 0),
                      ],
                    ),
                    border: Border.all(color: gold.withValues(alpha: .22)),
                  ),
                  child: Image.asset(
                    'assets/brand/seer.webp',
                    width: 60,
                    height: 60,
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'LOTM Reader',
                  style: serifStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w500,
                    letterSpacing: .3,
                  ),
                ),
                const SizedBox(height: 22),
                if (error == null)
                  const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'Unable to open the library.\n$error',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: muted),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    }
    final titles = [
      'Library',
      'Progress',
      'Bookmarks',
      'Downloads',
      'Settings',
    ];
    final rewards = habits?.rewardsWaiting() ?? 0;
    final streak = habits?.currentStreak() ?? 0;
    final flameColor = streak > 0 ? streakTier(streak).color : muted;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 62,
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: panel,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: gold.withValues(alpha: .26)),
              ),
              child: Image.asset('assets/brand/seer.webp'),
            ),
            const SizedBox(width: 12),
            Text(
              titles[tab],
              style: serifStyle(
                fontSize: 24,
                fontWeight: FontWeight.w600,
                letterSpacing: -.2,
              ),
            ),
          ],
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: strokeSubtle),
        ),
        actions: [
          if (habits != null) ...[
            Tooltip(
              message: 'Reading streak — open Progress',
              child: InkWell(
                borderRadius: BorderRadius.circular(50),
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => tab = 1);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: streak > 0
                        ? flameColor.withValues(alpha: .12)
                        : panel,
                    borderRadius: BorderRadius.circular(50),
                    border: Border.all(
                      color: streak > 0
                          ? flameColor.withValues(alpha: .32)
                          : strokeSubtle,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.local_fire_department_rounded,
                        size: 16,
                        color: flameColor,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '$streak',
                        style: TextStyle(
                          color: streak > 0 ? inkText : muted,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          fontFeatures: tabularFigures,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Tooltip(
              message: auth!.user == null
                  ? 'Sign in to sync reading'
                  : 'Reader account',
              child: InkWell(
                borderRadius: BorderRadius.circular(50),
                onTap: _account,
                child: Container(
                  width: 36,
                  height: 36,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: auth!.user == null
                        ? panel
                        : gold.withValues(alpha: .16),
                    border: Border.all(
                      color: auth!.user == null
                          ? strokeSubtle
                          : gold.withValues(alpha: .42),
                    ),
                  ),
                  child: auth!.user == null
                      ? const Icon(
                          Icons.person_outline_rounded,
                          size: 19,
                          color: inkText,
                        )
                      : Text(
                          auth!.email!.substring(0, 1).toUpperCase(),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: gold,
                          ),
                        ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: AnimatedSwitcher(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 220),
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(.02, 0),
                end: Offset.zero,
              ).animate(animation),
              child: child,
            ),
          ),
          child: KeyedSubtree(
            key: ValueKey(tab),
            child: switch (tab) {
              0 => _library(),
              1 =>
                habits != null
                    ? ResponsiveCenter(
                        child: ProgressScreen(
                          habits: habits!,
                          editions: library!.editions,
                          onOpenSettings: () => setState(() => tab = 4),
                        ),
                      )
                    : const SizedBox.shrink(),
              2 => _bookmarks(),
              3 => _downloads(),
              _ => _settings(),
            },
          ),
        ),
      ),
      bottomNavigationBar: _ModernNavBar(
        selectedIndex: tab,
        rewardsBadge: rewards,
        downloading: downloads!.busy,
        onSelect: (value) {
          HapticFeedback.selectionClick();
          setState(() => tab = value);
          if (value == 3 || value == 4) _measure();
        },
      ),
    );
  }

  Widget _library() {
    final recent = _mostRecentReading();
    final savedCount = library!.editions
        .where((e) => library!.status(e).complete)
        .length;
    return ResponsiveCenter(
      child: ListView(
        key: const PageStorageKey('library'),
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
        children: [
          MotionEntry(child: _LibraryHero(savedCount: savedCount)),
          if (recent != null)
            MotionEntry(
              delay: 30,
              child: _continueReadingCard(
                recent.edition,
                recent.chapter,
                recent.ratio,
              ),
            ),
          if (habits != null) MotionEntry(delay: 50, child: _habitStrip()),
          if (downloads!.busy)
            MotionEntry(
              delay: 60,
              child: ReaderPanel(
                accent: true,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                child: InkWell(
                  onTap: () => setState(() => tab = 3),
                  borderRadius: BorderRadius.circular(14),
                  child: Row(
                    children: [
                      const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2.2),
                      ),
                      const SizedBox(width: 14),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Saving your offline library',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'You can keep reading while editions download.',
                              style: TextStyle(fontSize: 12, color: muted),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.arrow_forward_rounded,
                        size: 19,
                        color: gold,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          const SectionLabel('Your novels'),
          for (final book in ['lotm', 'coi'])
            MotionEntry(
              key: ValueKey(book),
              delay: book == 'lotm' ? 80 : 140,
              child: _book(book),
            ),
        ],
      ),
    );
  }

  Widget _continueReadingCard(
    Edition edition,
    Chapter chapter,
    double scrollRatio,
  ) {
    final pct =
        (((chapter.slug - 1 + scrollRatio) /
                    math.max(1, edition.chapters.length)) *
                100)
            .clamp(0, 100);
    return ReaderPanel(
      accent: true,
      padding: const EdgeInsets.all(14),
      child: InkWell(
        onTap: () => _open(edition, chapter),
        borderRadius: BorderRadius.circular(14),
        child: Row(
          children: [
            BookCoverArt(
              book: edition.book,
              width: 44,
              height: 60,
              compact: true,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'PICK UP WHERE YOU LEFT OFF',
                    style: TextStyle(
                      color: gold,
                      fontSize: 10,
                      letterSpacing: 1.4,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    chapter.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${edition.title} · Ch. ${chapter.slug} · ${pct.toStringAsFixed(0)}%',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: muted,
                      fontSize: 11.5,
                      fontFeatures: tabularFigures,
                    ),
                  ),
                  const SizedBox(height: 8),
                  GlowBar(
                    value: (pct / 100).clamp(0.0, 1.0),
                    height: 4,
                    track: surfaceRecessed,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Container(
              width: 38,
              height: 38,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: gold,
              ),
              child: const Icon(
                Icons.play_arrow_rounded,
                color: ink,
                size: 22,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _habitStrip() {
    final store = habits!;
    final streak = store.currentStreak();
    final tier = streakTier(streak);
    final goalMet = store.goalMetToday;
    final waiting = store.rewardsWaiting();
    return ReaderPanel(
      accent: waiting > 0,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() => tab = 1);
        },
        borderRadius: BorderRadius.circular(14),
        child: Row(
          children: [
            GlowRing(
              value: store.todayGoalProgress,
              size: 40,
              stroke: 3.5,
              colors: goalMet
                  ? const [Color(0xff429d79), sageGreen]
                  : const [goldDeep, gold],
              track: surfaceRecessed,
              child: Icon(
                goalMet
                    ? Icons.check_rounded
                    : Icons.local_fire_department_rounded,
                size: 19,
                color: goalMet ? sageGreen : tier.color,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '$streak-day streak',
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13.5,
                            fontFeatures: tabularFigures,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${store.todayXp}/${store.goalTargetXp} XP today',
                        style: const TextStyle(
                          color: muted,
                          fontSize: 11.5,
                          fontFeatures: tabularFigures,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  GlowBar(
                    value: store.todayGoalProgress,
                    height: 4.5,
                    colors: goalMet
                        ? const [Color(0xff429d79), sageGreen]
                        : const [goldDeep, gold],
                    track: surfaceRecessed,
                  ),
                  if (waiting > 0) ...[
                    const SizedBox(height: 7),
                    Text(
                      store.chestAvailable()
                          ? 'Your mystery chest is ready to open'
                          : 'A weekly reward is ready to claim',
                      style: const TextStyle(
                        color: gold,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            if (waiting > 0)
              const Pulse(
                radius: 50,
                child: Icon(Icons.redeem_rounded, size: 22, color: gold),
              )
            else
              const Icon(Icons.chevron_right_rounded, size: 20, color: muted),
          ],
        ),
      ),
    );
  }

  Widget _book(String book) {
    final editions = library!.editions.where((e) => e.book == book).toList();
    final isLotm = book == 'lotm';
    final maxChapters = editions.isEmpty
        ? 0
        : editions
              .map((e) => e.chapters.length)
              .reduce((a, b) => a > b ? a : b);
    return ReaderPanel(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              BookCoverArt(book: book, width: 74, height: 102),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isLotm ? 'BOOK I' : 'BOOK II',
                      style: TextStyle(
                        color: isLotm ? gold : crimsonAccent,
                        fontSize: 10,
                        letterSpacing: 1.8,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isLotm
                          ? 'Lord of the\nMysteries'
                          : 'Circle of\nInevitability',
                      style: serifStyle(
                        fontSize: 25,
                        fontWeight: FontWeight.w600,
                        height: 1.12,
                        letterSpacing: -.3,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Cuttlefish That Loves Diving',
                      style: TextStyle(color: muted, fontSize: 12),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${editions.length} ${editions.length == 1 ? 'edition' : 'editions'} · $maxChapters chapters',
                      style: const TextStyle(
                        color: dimText,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        fontFeatures: tabularFigures,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          for (var i = 0; i < editions.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            _edition(editions[i]),
          ],
        ],
      ),
    );
  }

  Widget _edition(Edition e) {
    final s = library!.status(e);
    final progress = reading!.progress[e.key];
    final slug = progress is Map ? progress['slug'] as int : 1;
    final ratio = progress is Map
        ? ((slug - 1 + (progress['scrollRatio'] as num)) /
                  math.max(1, e.chapters.length))
              .clamp(0.0, 1.0)
              .toDouble()
        : 0.0;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surfaceRecessed,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: s.complete ? sageGreen.withValues(alpha: .22) : strokeSubtle,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      e.language,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          '${e.chapters.length} chapters',
                          style: const TextStyle(
                            color: muted,
                            fontSize: 11.5,
                            fontFeatures: tabularFigures,
                          ),
                        ),
                        StatusPill(
                          s.complete
                              ? 'Saved · ${formatBytes(s.bytes)}'
                              : s.active
                              ? 'Downloading'
                              : 'Online',
                          icon: s.complete
                              ? Icons.offline_pin_rounded
                              : s.active
                              ? Icons.downloading_rounded
                              : Icons.public_rounded,
                          ready: s.complete,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (!s.complete)
                IconButton(
                  color: gold,
                  style: IconButton.styleFrom(
                    backgroundColor: panel,
                    side: const BorderSide(color: strokeSubtle),
                  ),
                  tooltip: s.done > 0 ? 'Resume download' : 'Download edition',
                  onPressed: downloads!.busy ? null : () => _download([e]),
                  icon: const Icon(Icons.download_rounded, size: 19),
                ),
            ],
          ),
          if (progress is Map) ...[
            const SizedBox(height: 11),
            Row(
              children: [
                Expanded(
                  child: GlowBar(
                    value: ratio,
                    height: 4,
                    track: panel,
                    colors: const [goldDeep, gold],
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  '${(ratio * 100).toStringAsFixed(0)}%',
                  style: const TextStyle(
                    color: gold,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    fontFeatures: tabularFigures,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (progress != null || s.complete)
                FilledButton.icon(
                  onPressed: () => _readEdition(e),
                  icon: const Icon(Icons.play_arrow_rounded, size: 18),
                  label: Text(
                    progress == null ? 'Read' : 'Continue · $slug',
                  ),
                )
              else
                FilledButton.tonalIcon(
                  onPressed: () => _readEdition(e),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xff232a36),
                    foregroundColor: gold,
                    side: BorderSide(color: gold.withValues(alpha: .26)),
                  ),
                  icon: const Icon(Icons.play_arrow_rounded, size: 18),
                  label: const Text('Read online'),
                ),
              OutlinedButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => ChapterList(
                      library: library!,
                      edition: e,
                      currentSlug: progress is Map ? slug : null,
                      onOpen: (c) => _open(e, c),
                    ),
                  ),
                ),
                icon: const Icon(Icons.format_list_bulleted_rounded, size: 17),
                label: const Text('Chapters'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _downloads() {
    final completed = library!.editions
        .where((e) => library!.status(e).complete)
        .length;
    return ResponsiveCenter(
      child: ListView(
        key: const PageStorageKey('downloads'),
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
        children: [
          MotionEntry(child: StorageCard(usage, onRefresh: _measure)),
          MotionEntry(
            delay: 50,
            child: ReaderPanel(
              accent: downloads!.busy,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      IconCapsule(
                        downloads!.busy
                            ? Icons.downloading_rounded
                            : Icons.cloud_download_outlined,
                        color: gold,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              downloads!.busy
                                  ? 'Saving your offline library'
                                  : 'Take the story with you',
                              style: serifStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w600,
                                height: 1.15,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '$completed of ${library!.editions.length} editions ready offline',
                              style: const TextStyle(
                                color: muted,
                                fontSize: 12,
                                fontFeatures: tabularFigures,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Downloads keep running when you switch apps or lock the screen. Each edition includes all chapters and available illustrations. You’ll get an alert when it’s ready.',
                    style: TextStyle(color: muted, fontSize: 12, height: 1.55),
                  ),
                  const SizedBox(height: 16),
                  if (downloads!.busy)
                    OutlinedButton.icon(
                      onPressed: downloads!.pause,
                      icon: const Icon(Icons.pause_rounded, size: 18),
                      label: const Text('Pause downloads'),
                    )
                  else
                    FilledButton.icon(
                      onPressed: _all,
                      icon: const Icon(
                        Icons.download_for_offline_rounded,
                        size: 18,
                      ),
                      label: const Text('Download all editions'),
                    ),
                  if (!downloads!.notificationsAllowed)
                    const Padding(
                      padding: EdgeInsets.only(top: 12),
                      child: Text(
                        'Notifications are disabled. Enable them in Android settings for completion alerts.',
                        style: TextStyle(color: muted, fontSize: 12),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SectionLabel('Editions'),
          for (final e in library!.editions)
            MotionEntry(
              key: ValueKey(e.key),
              child: DownloadCard(
                edition: e,
                status: library!.status(e),
                queued: downloads!.queued.contains(e.key),
                busy: downloads!.busy,
                onDownload: () => _download([e]),
                onRemove: () => _remove(e),
                onVerify: () => _verify(e),
                onRead: () => _readEdition(e),
              ),
            ),
        ],
      ),
    );
  }

  Widget _bookmarks() {
    final entries = reading!.bookmarks.entries.toList()
      ..sort(
        (a, b) => ((b.value['updatedAt'] ?? 0) as num).compareTo(
          (a.value['updatedAt'] ?? 0) as num,
        ),
      );
    if (entries.isEmpty) {
      return Center(
        child: MotionEntry(
          child: Padding(
            padding: const EdgeInsets.all(36),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 96,
                  height: 96,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        gold.withValues(alpha: .16),
                        gold.withValues(alpha: .02),
                      ],
                    ),
                    border: Border.all(color: gold.withValues(alpha: .24)),
                  ),
                  child: const Icon(
                    Icons.bookmark_border_rounded,
                    size: 40,
                    color: gold,
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'Keep the clues close.',
                  style: serifStyle(
                    fontSize: 27,
                    fontWeight: FontWeight.w500,
                    letterSpacing: -.3,
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Bookmark a chapter and add a note while reading. Your saved moments will appear here.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: muted, height: 1.6, fontSize: 13.5),
                ),
                const SizedBox(height: 22),
                FilledButton.tonalIcon(
                  onPressed: () => setState(() => tab = 0),
                  style: FilledButton.styleFrom(
                    backgroundColor: panelElevated,
                    foregroundColor: gold,
                    side: BorderSide(color: gold.withValues(alpha: .28)),
                  ),
                  icon: const Icon(Icons.auto_stories_rounded, size: 18),
                  label: const Text('Browse library'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return ResponsiveCenter(
      child: ListView(
        key: const PageStorageKey('bookmarks'),
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
        children: [
          SectionLabel('${entries.length} saved moments'),
          for (final b in entries) _bookmarkCard(b),
        ],
      ),
    );
  }

  Widget _bookmarkCard(MapEntry<String, dynamic> b) {
    final value = b.value as Map;
    final parts = b.key.split('/');
    final bookKey = parts.isNotEmpty ? parts[0] : 'lotm';
    final editionKey = parts.length >= 2 ? '${parts[0]}/${parts[1]}' : '';
    final slug = parts.length >= 3 ? int.tryParse(parts[2]) : null;
    final edition = library!.editions
        .where((e) => e.key == editionKey)
        .firstOrNull;
    final note = (value['note'] as String? ?? '').trim();
    final date = _formatBookmarkDate(value['updatedAt'] as num?);
    final bookTag = bookKey == 'coi' ? 'COI' : 'LOTM';
    final tagColor = bookKey == 'coi' ? crimsonAccent : gold;
    return MotionEntry(
      key: ValueKey(b.key),
      child: ReaderPanel(
        padding: const EdgeInsets.all(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () {
            if (edition != null && slug != null) {
              final c = edition.chapter(slug);
              if (c != null) _open(edition, c);
            }
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  StatusPill(
                    slug != null ? '$bookTag · Ch. $slug' : bookTag,
                    icon: Icons.bookmark_rounded,
                    color: tagColor,
                  ),
                  if (edition != null) ...[
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        edition.language,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: muted, fontSize: 11.5),
                      ),
                    ),
                  ] else
                    const Spacer(),
                  if (date.isNotEmpty)
                    Text(
                      date,
                      style: const TextStyle(color: dimText, fontSize: 11),
                    ),
                ],
              ),
              const SizedBox(height: 11),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      value['title'] as String? ?? b.key,
                      style: serifStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w600,
                        height: 1.2,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: muted,
                  ),
                ],
              ),
              if (note.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                  decoration: BoxDecoration(
                    color: surfaceRecessed,
                    borderRadius: BorderRadius.circular(12),
                    border: Border(
                      left: BorderSide(
                        color: tagColor.withValues(alpha: .65),
                        width: 3,
                      ),
                    ),
                  ),
                  child: Text(
                    note,
                    style: const TextStyle(
                      color: muted,
                      fontSize: 12.5,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _settings() => ResponsiveCenter(
    child: ListView(
      key: const PageStorageKey('settings'),
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
      children: [
        MotionEntry(
          child: ReaderPanel(
            accent: true,
            padding: const EdgeInsets.all(16),
            child: InkWell(
              onTap: _account,
              borderRadius: BorderRadius.circular(14),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: gold.withValues(alpha: .15),
                      border: Border.all(color: gold.withValues(alpha: .38)),
                    ),
                    child: auth!.user == null
                        ? const Icon(
                            Icons.person_outline_rounded,
                            color: gold,
                            size: 24,
                          )
                        : Text(
                            auth!.email!.substring(0, 1).toUpperCase(),
                            style: serifStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w600,
                              color: gold,
                            ),
                          ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          auth!.email ?? 'Your reader account',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          auth!.user == null
                              ? 'Google or email · sync with the website'
                              : sync!.syncing
                              ? 'Syncing…'
                              : sync!.error ?? 'Reading progress and activity',
                          style: const TextStyle(color: muted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: muted),
                ],
              ),
            ),
          ),
        ),
        const SectionLabel('Your reader'),
        MotionEntry(
          delay: 60,
          child: ReaderPanel(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              children: [
                const ListTile(
                  leading: IconCapsule(Icons.palette_outlined, color: gold),
                  title: Text(
                    'Appearance',
                    style: TextStyle(fontWeight: FontWeight.w500, fontSize: 14.5),
                  ),
                  subtitle: Text(
                    'Open settings inside a chapter for themes, fonts, spacing, and text controls.',
                    style: TextStyle(color: muted, fontSize: 12, height: 1.4),
                  ),
                ),
                const Divider(indent: 68, endIndent: 16),
                ListTile(
                  leading: const IconCapsule(
                    Icons.save_alt_rounded,
                    color: skyBlue,
                  ),
                  title: const Text(
                    'Export reading backup',
                    style: TextStyle(fontWeight: FontWeight.w500, fontSize: 14.5),
                  ),
                  subtitle: const Text(
                    'Progress, bookmarks, notes, and settings',
                    style: TextStyle(color: muted, fontSize: 12),
                  ),
                  trailing: const Icon(
                    Icons.chevron_right_rounded,
                    color: muted,
                  ),
                  onTap: _export,
                ),
                const Divider(indent: 68, endIndent: 16),
                ListTile(
                  leading: const IconCapsule(
                    Icons.restore_rounded,
                    color: sageGreen,
                  ),
                  title: const Text(
                    'Restore reading backup',
                    style: TextStyle(fontWeight: FontWeight.w500, fontSize: 14.5),
                  ),
                  trailing: const Icon(
                    Icons.chevron_right_rounded,
                    color: muted,
                  ),
                  onTap: _import,
                ),
              ],
            ),
          ),
        ),
        if (habits != null) ...[
          const SectionLabel('Daily goal & reminders'),
          MotionEntry(
            delay: 90,
            child: ReaderPanel(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const ListTile(
                    leading: IconCapsule(
                      Icons.local_fire_department_rounded,
                      color: ember,
                    ),
                    title: Text(
                      'Daily goal',
                      style: TextStyle(
                        fontWeight: FontWeight.w500,
                        fontSize: 14.5,
                      ),
                    ),
                    subtitle: Text(
                      'Pick a pace you can keep. Pages earn 2 XP, chapters earn 25.',
                      style: TextStyle(color: muted, fontSize: 12, height: 1.4),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final cols = constraints.maxWidth >= 460 ? 4 : 2;
                        final width =
                            (constraints.maxWidth - (cols - 1) * 8) / cols;
                        return Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final entry in dailyGoals.entries)
                              _goalTile(
                                width: width,
                                label: entry.value.label,
                                xp: entry.value.xp,
                                hint: entry.value.hint,
                                selected: habits!.goal == entry.key,
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  unawaited(_setGoal(entry.key));
                                },
                              ),
                          ],
                        );
                      },
                    ),
                  ),
                  const Divider(indent: 16, endIndent: 16),
                  SwitchListTile(
                    secondary: const IconCapsule(
                      Icons.notifications_active_outlined,
                      color: gold,
                    ),
                    title: const Text(
                      'Daily reminder',
                      style: TextStyle(
                        fontWeight: FontWeight.w500,
                        fontSize: 14.5,
                      ),
                    ),
                    subtitle: Text(
                      habits!.remindersEnabled
                          ? 'Every day at ${_formatTime(habits!.reminderTime)}'
                          : 'Off — enable to stay on track',
                      style: const TextStyle(color: muted, fontSize: 12),
                    ),
                    value: habits!.remindersEnabled,
                    onChanged: (value) => unawaited(_setReminders(value)),
                  ),
                  if (habits!.remindersEnabled) ...[
                    const Divider(indent: 68, endIndent: 16),
                    ListTile(
                      leading: const IconCapsule(
                        Icons.schedule_rounded,
                        color: gold,
                      ),
                      title: const Text(
                        'Reminder time',
                        style: TextStyle(
                          fontWeight: FontWeight.w500,
                          fontSize: 14.5,
                        ),
                      ),
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: surfaceRecessed,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: strokeSubtle),
                        ),
                        child: Text(
                          _formatTime(habits!.reminderTime),
                          style: const TextStyle(
                            color: gold,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            fontFeatures: tabularFigures,
                          ),
                        ),
                      ),
                      onTap: () => unawaited(_chooseReminderTime()),
                    ),
                  ],
                  const Divider(indent: 68, endIndent: 16),
                  SwitchListTile(
                    secondary: const IconCapsule(
                      Icons.mark_email_unread_outlined,
                      color: mystic,
                    ),
                    title: const Text(
                      'Come-back nudge',
                      style: TextStyle(
                        fontWeight: FontWeight.w500,
                        fontSize: 14.5,
                      ),
                    ),
                    subtitle: const Text(
                      'Remind me after 2 days away from the reader',
                      style: TextStyle(color: muted, fontSize: 12),
                    ),
                    value: habits!.winBackEnabled,
                    onChanged: (value) => unawaited(_setWinBack(value)),
                  ),
                  if (notificationsAllowed == false)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: ember.withValues(alpha: .10),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: ember.withValues(alpha: .28),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Android notifications are blocked for this app.',
                                style: TextStyle(color: inkText, fontSize: 12),
                              ),
                            ),
                            TextButton(
                              onPressed: () =>
                                  unawaited(_requestNotificationPermission()),
                              child: const Text('Enable'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  const Divider(indent: 68, endIndent: 16),
                  SwitchListTile(
                    secondary: const IconCapsule(
                      Icons.bolt_rounded,
                      color: gold,
                    ),
                    title: const Text(
                      'XP popups while reading',
                      style: TextStyle(
                        fontWeight: FontWeight.w500,
                        fontSize: 14.5,
                      ),
                    ),
                    subtitle: const Text(
                      'Show earned XP and goal progress briefly in the reader',
                      style: TextStyle(color: muted, fontSize: 12),
                    ),
                    value: habits!.readerHud,
                    onChanged: (value) =>
                        unawaited(habits!.setReaderHud(value)),
                  ),
                  const Divider(indent: 68, endIndent: 16),
                  ListTile(
                    leading: const IconCapsule(Icons.ac_unit, color: frost),
                    title: const Text(
                      'Streak freezes',
                      style: TextStyle(
                        fontWeight: FontWeight.w500,
                        fontSize: 14.5,
                      ),
                    ),
                    subtitle: Text(
                      '${habits!.freezes} of $maxFreezes banked · earned every $freezeEveryStreak streak days and used automatically. '
                      'Missed too many? Earn $rescueGoalMultiplier× your goal the day you return to rescue the streak.',
                      style: const TextStyle(
                        color: muted,
                        fontSize: 12,
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        const SectionLabel('Storage'),
        MotionEntry(delay: 120, child: StorageCard(usage, onRefresh: _measure)),
        const SectionLabel('About'),
        ReaderPanel(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            children: [
              const ListTile(
                leading: IconCapsule(Icons.public_rounded, color: gold),
                title: Text(
                  'Chapter source',
                  style: TextStyle(fontWeight: FontWeight.w500, fontSize: 14.5),
                ),
                subtitle: Text(
                  defaultSource,
                  style: TextStyle(color: muted, fontSize: 12),
                ),
              ),
              const Divider(indent: 68, endIndent: 16),
              ListTile(
                leading: const IconCapsule(
                  Icons.description_outlined,
                  color: skyBlue,
                ),
                title: const Text(
                  'License and credits',
                  style: TextStyle(fontWeight: FontWeight.w500, fontSize: 14.5),
                ),
                trailing: const Icon(Icons.chevron_right_rounded, color: muted),
                onTap: () async {
                  final text = await rootBundle.loadString('assets/license.md');
                  if (!mounted) return;
                  await Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => Scaffold(
                        appBar: AppBar(
                          title: Text(
                            'License and credits',
                            style: serifStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        body: SingleChildScrollView(
                          padding: const EdgeInsets.all(24),
                          child: SelectableText(
                            text,
                            style: const TextStyle(height: 1.6),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
              const Divider(indent: 68, endIndent: 16),
              const ListTile(
                leading: IconCapsule(Icons.info_outline_rounded, color: muted),
                title: Text(
                  'LOTM Reader · 1.1.0',
                  style: TextStyle(fontWeight: FontWeight.w500, fontSize: 14.5),
                ),
                subtitle: Text(
                  'Fan translations. Support the original author and licensed releases.',
                  style: TextStyle(color: muted, fontSize: 12, height: 1.4),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _goalTile({
    required double width,
    required String label,
    required int xp,
    required String hint,
    required bool selected,
    required VoidCallback onTap,
  }) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(14),
    child: AnimatedContainer(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 220),
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: selected ? gold.withValues(alpha: .14) : surfaceRecessed,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: selected ? gold.withValues(alpha: .55) : strokeSubtle,
          width: selected ? 1.3 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                    color: selected ? gold : inkText,
                  ),
                ),
              ),
              if (selected)
                const Icon(Icons.check_circle_rounded, size: 15, color: gold),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '$xp XP',
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 15,
              fontFeatures: tabularFigures,
            ),
          ),
          const SizedBox(height: 2),
          Text(hint, style: const TextStyle(color: muted, fontSize: 10.5)),
        ],
      ),
    ),
  );
}

class _LibraryHero extends StatelessWidget {
  const _LibraryHero({required this.savedCount});
  final int savedCount;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 14),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(24),
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xff1c222e), Color(0xff141a24), Color(0xff0f141d)],
      ),
      border: Border.all(color: gold.withValues(alpha: .26)),
      boxShadow: const [
        BoxShadow(
          color: Color(0x4d000000),
          blurRadius: 24,
          offset: Offset(0, 10),
        ),
      ],
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Stack(
        children: [
          const Positioned.fill(child: CustomPaint(painter: _HeroMistPainter())),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 20, 22, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: gold,
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Flexible(
                      child: Text(
                        'BEYOND THE GRAY FOG',
                        style: TextStyle(
                          color: gold,
                          fontSize: 10,
                          letterSpacing: 2.3,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'Another chapter.\nAnother world.',
                  style: serifStyle(
                    fontSize: 33,
                    height: 1.08,
                    letterSpacing: -.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Read online, wherever the story takes you.\nSave an edition for the moments without a signal.',
                  style: TextStyle(color: muted, height: 1.55, fontSize: 12.5),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    const StatusPill(
                      '2 novels',
                      icon: Icons.menu_book_outlined,
                    ),
                    const StatusPill('5 editions', icon: Icons.translate),
                    StatusPill(
                      '$savedCount saved',
                      icon: Icons.offline_pin_outlined,
                      ready: true,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// Delicate celestial rings and warm twilight glow behind the library hero.
class _HeroMistPainter extends CustomPainter {
  const _HeroMistPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final origin = Offset(size.width * .92, size.height * .12);
    canvas.drawCircle(
      origin,
      size.width * .62,
      Paint()
        ..shader = RadialGradient(
          colors: [gold.withValues(alpha: .16), gold.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: origin, radius: size.width * .62)),
    );
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .9
      ..color = gold.withValues(alpha: .11);
    canvas.drawCircle(origin, size.width * .24, ring);
    canvas.drawCircle(origin, size.width * .39, ring);
    canvas.drawCircle(
      origin,
      size.width * .54,
      ring..color = gold.withValues(alpha: .06),
    );
    // Subtle top rim sheen.
    canvas.drawLine(
      const Offset(24, .5),
      Offset(size.width - 24, .5),
      Paint()
        ..shader = LinearGradient(
          colors: [
            Colors.white.withValues(alpha: 0),
            gold.withValues(alpha: .30),
            Colors.white.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromLTWH(24, 0, size.width - 48, 1)),
    );
  }

  @override
  bool shouldRepaint(_HeroMistPainter old) => false;
}

/// Sleek obsidian docked bottom navigation bar with animated active gold pill
/// and generous horizontal breathing room on 360px phones.
class _ModernNavBar extends StatelessWidget {
  const _ModernNavBar({
    required this.selectedIndex,
    required this.rewardsBadge,
    required this.downloading,
    required this.onSelect,
  });
  final int selectedIndex;
  final int rewardsBadge;
  final bool downloading;
  final ValueChanged<int> onSelect;

  static const _items = [
    (
      label: 'Library',
      icon: Icons.auto_stories_outlined,
      selectedIcon: Icons.auto_stories_rounded,
    ),
    (
      label: 'Progress',
      icon: Icons.local_fire_department_outlined,
      selectedIcon: Icons.local_fire_department_rounded,
    ),
    (
      label: 'Bookmarks',
      icon: Icons.bookmark_border_rounded,
      selectedIcon: Icons.bookmark_rounded,
    ),
    (
      label: 'Downloads',
      icon: Icons.download_outlined,
      selectedIcon: Icons.download_rounded,
    ),
    (
      label: 'Settings',
      icon: Icons.tune_outlined,
      selectedIcon: Icons.tune_rounded,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xff0c1119),
        border: Border(top: BorderSide(color: Color(0x18ffffff))),
        boxShadow: [
          BoxShadow(
            color: Color(0x66000000),
            blurRadius: 18,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
          child: Row(
            children: [
              for (var i = 0; i < _items.length; i++)
                Expanded(
                  child: _navItem(
                    context,
                    index: i,
                    label: _items[i].label,
                    icon: _items[i].icon,
                    selectedIcon: _items[i].selectedIcon,
                    selected: selectedIndex == i,
                    reduce: reduce,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _navItem(
    BuildContext context, {
    required int index,
    required String label,
    required IconData icon,
    required IconData selectedIcon,
    required bool selected,
    required bool reduce,
  }) {
    Widget iconWidget = Icon(
      selected ? selectedIcon : icon,
      size: 21,
      color: selected ? gold : muted,
    );
    if (index == 1 && rewardsBadge > 0) {
      iconWidget = Badge(
        backgroundColor: gold,
        textColor: ink,
        label: Text(
          '$rewardsBadge',
          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800),
        ),
        child: iconWidget,
      );
    } else if (index == 3 && downloading) {
      iconWidget = Badge(
        backgroundColor: sageGreen,
        smallSize: 7,
        child: iconWidget,
      );
    }
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        onTap: () => onSelect(index),
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: reduce
                    ? Duration.zero
                    : const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                width: selected ? 48 : 34,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected
                      ? gold.withValues(alpha: .16)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(50),
                  border: Border.all(
                    color: selected
                        ? gold.withValues(alpha: .32)
                        : Colors.transparent,
                  ),
                ),
                child: iconWidget,
              ),
              const SizedBox(height: 3),
              Text(
                label,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.fade,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  color: selected ? inkText : dimText,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
