import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'auth_store.dart';
import 'cloud_sync.dart';
import 'design.dart';
import 'motion.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key, required this.auth, required this.sync});
  final AuthStore auth;
  final CloudSync sync;
  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  bool _register = false;
  bool _obscure = true;
  @override
  void initState() {
    super.initState();
    widget.auth.addListener(_refresh);
    widget.sync.addListener(_refresh);
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.auth.removeListener(_refresh);
    widget.sync.removeListener(_refresh);
    _email.dispose();
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  Future<void> _emailSignIn() async {
    if (!_form.currentState!.validate()) return;
    if (await widget.auth.emailSignIn(
      _email.text,
      _password.text,
      register: _register,
    )) {
      _password.clear();
      _confirmation.clear();
    } else {
      _showSignInError();
    }
  }

  Future<void> _googleSignIn() async {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    if (!await widget.auth.googleSignIn()) _showSignInError();
  }

  void _showSignInError() {
    if (!mounted || widget.auth.error == null) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(widget.auth.error!),
          duration: const Duration(seconds: 8),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final auth = widget.auth;
    final sync = widget.sync;
    final recentDays =
        (sync.daily.keys.toList()..sort((a, b) => b.compareTo(a)))
            .take(7)
            .toList();
    final maxDaily = recentDays.fold<int>(
      1,
      (m, day) => math.max(m, ((sync.daily[day] as num?) ?? 0).toInt()),
    );
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 62,
        title: Text(
          'Reader account',
          style: serifStyle(fontSize: 22, fontWeight: FontWeight.w600),
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: strokeSubtle),
        ),
      ),
      body: ResponsiveCenter(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 32),
          children: [
            MotionEntry(
              child: ReaderPanel(
                accent: true,
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: surfaceRecessed,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: gold.withValues(alpha: .35),
                            ),
                          ),
                          child: Image.asset('assets/brand/seer.webp'),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                auth.user == null
                                    ? 'CLOUD SYNC'
                                    : 'SIGNED IN',
                                style: const TextStyle(
                                  color: gold,
                                  fontSize: 10,
                                  letterSpacing: 1.8,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                auth.user == null
                                    ? 'Your story, everywhere.'
                                    : 'Welcome back.',
                                style: serifStyle(
                                  fontSize: 27,
                                  fontWeight: FontWeight.w600,
                                  height: 1.1,
                                  letterSpacing: -.3,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      auth.email ??
                          'Sign in with your LOTM Reader account to sync your last chapter, reading activity, streaks, XP and achievements with the website.',
                      style: const TextStyle(
                        color: muted,
                        height: 1.55,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (auth.user != null) ...[
              MotionEntry(
                delay: 70,
                child: ReaderPanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SectionLabel('Reading activity'),
                      Row(
                        children: [
                          Expanded(
                            child: _stat('${sync.todayPages}', 'Pages today'),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _stat(
                              '${sync.chapters.values.fold<int>(0, (a, b) => a + (b as num).toInt())}',
                              'Chapters reached',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: surfaceRecessed,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: strokeSubtle),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                IconCapsule(
                                  sync.error != null
                                      ? Icons.cloud_off_outlined
                                      : Icons.cloud_done_outlined,
                                  color: sync.error != null
                                      ? Theme.of(context).colorScheme.error
                                      : sageGreen,
                                  size: 34,
                                  iconSize: 17,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    sync.syncing
                                        ? 'Syncing your reading…'
                                        : sync.error ??
                                              (sync.pending > 0
                                                  ? '${sync.pending} pages waiting to sync'
                                                  : 'Your reading is synced'),
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: inkText,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (sync.syncing)
                              const Padding(
                                padding: EdgeInsets.only(top: 12),
                                child: LinearProgressIndicator(minHeight: 3),
                              ),
                            const SizedBox(height: 12),
                            OutlinedButton.icon(
                              onPressed: sync.syncing
                                  ? null
                                  : () => sync.synchronize(),
                              icon: const Icon(Icons.sync_rounded, size: 18),
                              label: const Text('Sync now'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (recentDays.isNotEmpty)
                MotionEntry(
                  delay: 120,
                  child: ReaderPanel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SectionLabel('Recent days'),
                        for (final day in recentDays)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 7),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 90,
                                  child: Text(
                                    day,
                                    style: const TextStyle(
                                      color: muted,
                                      fontSize: 12,
                                      fontFeatures: tabularFigures,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: GlowBar(
                                    value:
                                        (((sync.daily[day] as num?) ?? 0) /
                                                maxDaily)
                                            .clamp(0.0, 1.0),
                                    height: 5,
                                    track: surfaceRecessed,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Text(
                                  '${sync.daily[day]} pages',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    fontFeatures: tabularFigures,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              OutlinedButton.icon(
                onPressed: auth.busy ? null : auth.signOut,
                icon: const Icon(Icons.logout_rounded, size: 18),
                label: const Text('Sign out'),
              ),
            ] else ...[
              MotionEntry(
                delay: 70,
                child: ReaderPanel(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (auth.error != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: Semantics(
                            liveRegion: true,
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Theme.of(
                                  context,
                                ).colorScheme.error.withValues(alpha: .10),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.error.withValues(alpha: .28),
                                ),
                              ),
                              child: Text(
                                auth.error!,
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.error,
                                  height: 1.45,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ),
                        ),
                      if (auth.busy)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: Semantics(
                            liveRegion: true,
                            child: Column(
                              children: [
                                const LinearProgressIndicator(minHeight: 3),
                                const SizedBox(height: 8),
                                Text(
                                  auth.busyMessage ?? 'Signing in…',
                                  style: const TextStyle(
                                    color: muted,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      SizedBox(
                        height: 52,
                        child: FilledButton.icon(
                          onPressed: auth.busy ? null : _googleSignIn,
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xfff3f5f8),
                            foregroundColor: const Color(0xff141923),
                            disabledBackgroundColor: const Color(
                              0xfff3f5f8,
                            ).withValues(alpha: .55),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(15),
                            ),
                          ),
                          icon: Image.asset(
                            'assets/brand/google_g.png',
                            width: 21,
                            height: 21,
                          ),
                          label: const Text('Continue with Google'),
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 20),
                        child: Row(
                          children: [
                            Expanded(child: Divider(color: strokeSubtle)),
                            Padding(
                              padding: EdgeInsets.symmetric(horizontal: 14),
                              child: Text(
                                'or use email',
                                style: TextStyle(color: dimText, fontSize: 12),
                              ),
                            ),
                            Expanded(child: Divider(color: strokeSubtle)),
                          ],
                        ),
                      ),
                      // Sleek pill switcher that keeps both labels cleanly on
                      // one line even with enlarged system text.
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: surfaceRecessed,
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(color: strokeSubtle),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: _modeTab(
                                label: 'Sign in',
                                selected: !_register,
                                enabled: !auth.busy,
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  setState(() => _register = false);
                                },
                              ),
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: _modeTab(
                                label: 'Create account',
                                selected: _register,
                                enabled: !auth.busy,
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  setState(() => _register = true);
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      AutofillGroup(
                        child: Form(
                          key: _form,
                          child: Column(
                            children: [
                              TextFormField(
                                controller: _email,
                                enabled: !auth.busy,
                                keyboardType: TextInputType.emailAddress,
                                autofillHints: const [AutofillHints.email],
                                textInputAction: TextInputAction.next,
                                decoration: const InputDecoration(
                                  labelText: 'Email',
                                  prefixIcon: Icon(
                                    Icons.alternate_email_rounded,
                                    size: 20,
                                  ),
                                ),
                                validator: (v) =>
                                    v != null &&
                                        RegExp(
                                          r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
                                        ).hasMatch(v.trim())
                                    ? null
                                    : 'Enter your email address',
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _password,
                                enabled: !auth.busy,
                                obscureText: _obscure,
                                maxLength: 256,
                                autofillHints: [
                                  _register
                                      ? AutofillHints.newPassword
                                      : AutofillHints.password,
                                ],
                                decoration: InputDecoration(
                                  labelText: 'Password',
                                  counterText: '',
                                  prefixIcon: const Icon(
                                    Icons.lock_outline_rounded,
                                    size: 20,
                                  ),
                                  suffixIcon: IconButton(
                                    tooltip: _obscure
                                        ? 'Show password'
                                        : 'Hide password',
                                    onPressed: () =>
                                        setState(() => _obscure = !_obscure),
                                    icon: Icon(
                                      _obscure
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined,
                                      size: 20,
                                    ),
                                  ),
                                ),
                                validator: (v) => (v?.length ?? 0) >= 8
                                    ? null
                                    : 'Use at least 8 characters',
                              ),
                              AnimatedSize(
                                duration: MediaQuery.disableAnimationsOf(
                                  context,
                                )
                                    ? Duration.zero
                                    : const Duration(milliseconds: 220),
                                child: _register
                                    ? Padding(
                                        padding: const EdgeInsets.only(top: 14),
                                        child: TextFormField(
                                          controller: _confirmation,
                                          enabled: !auth.busy,
                                          obscureText: true,
                                          maxLength: 256,
                                          decoration: const InputDecoration(
                                            labelText: 'Confirm password',
                                            counterText: '',
                                            prefixIcon: Icon(
                                              Icons.verified_user_outlined,
                                              size: 20,
                                            ),
                                          ),
                                          validator: (v) => v == _password.text
                                              ? null
                                              : 'The passwords do not match',
                                        ),
                                      )
                                    : const SizedBox.shrink(),
                              ),
                              const SizedBox(height: 20),
                              SizedBox(
                                width: double.infinity,
                                height: 52,
                                child: FilledButton(
                                  onPressed: auth.busy ? null : _emailSignIn,
                                  child: Text(
                                    _register ? 'Create account' : 'Sign in',
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 6, vertical: 10),
              child: Text(
                'Reading works without an account. Offline activity, streaks and XP are saved and sync when you reconnect. Downloads, bookmarks, notes, reminders and appearance settings stay on this device; export a backup to move them.',
                style: TextStyle(color: muted, fontSize: 12, height: 1.6),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _modeTab({
    required String label,
    required bool selected,
    required bool enabled,
    required VoidCallback onTap,
  }) => InkWell(
    onTap: enabled ? onTap : null,
    borderRadius: BorderRadius.circular(11),
    child: AnimatedContainer(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 200),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: selected ? panelElevated : Colors.transparent,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(
          color: selected ? gold.withValues(alpha: .36) : Colors.transparent,
        ),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          label,
          maxLines: 1,
          style: TextStyle(
            fontSize: 13,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? gold : muted,
          ),
        ),
      ),
    ),
  );

  Widget _stat(String value, String label) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: surfaceRecessed,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: strokeSubtle),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: serifStyle(
            fontSize: 34,
            fontWeight: FontWeight.w600,
            color: gold,
            height: 1.05,
            fontFeatures: tabularFigures,
          ),
        ),
        const SizedBox(height: 4),
        Text(label, style: const TextStyle(color: muted, fontSize: 12)),
      ],
    ),
  );
}
