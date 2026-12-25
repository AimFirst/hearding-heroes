import 'dart:async';

import 'package:flutter/widgets.dart';

import '../domain/domain.dart';
import '../persistence/persistence.dart';
import 'hcaptcha_widget.dart';
import 'ui_theme.dart';
import 'ui_widgets.dart';

/// Pure-Widgets modal for optional Supabase Email + Password authentication,
/// manual cloud sync, sign-out, and two-step cloud account deletion.
class CloudSaveModal extends StatefulWidget {
  /// Creates the cloud save modal bound to [coordinator].
  const CloudSaveModal({
    required this.coordinator,
    this.hcaptchaBuilder,
    super.key,
  });

  /// Active sync coordinator managing auth and sync state.
  final SyncCoordinator coordinator;

  /// Optional builder override for hCaptcha widget (used in widget tests).
  final HCaptchaWidgetBuilder? hcaptchaBuilder;

  @override
  State<CloudSaveModal> createState() => _CloudSaveModalState();
}

class _CloudSaveModalState extends State<CloudSaveModal> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final FocusNode _emailFocus = FocusNode();
  final FocusNode _passwordFocus = FocusNode();
  final HCaptchaController _captchaController = HCaptchaController();

  bool _isCreateMode = false;
  bool _showPassword = false;
  bool _busy = false;
  bool _confirmDelete = false;
  String? _captchaToken;
  String? _captchaError;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  void _resetCaptcha() {
    _captchaToken = null;
    _captchaError = null;
    _captchaController.reset();
  }

  void _switchAuthMode(bool createMode) {
    if (_isCreateMode == createMode) {
      return;
    }
    setState(() {
      _isCreateMode = createMode;
      _resetCaptcha();
    });
  }

  Future<void> _submitAuth() async {
    if (_busy) {
      return;
    }
    if (widget.coordinator.requiresCaptcha && _captchaToken == null) {
      return;
    }
    final String? token = _captchaToken;
    setState(() {
      _busy = true;
      _captchaError = null;
    });
    final bool ok = _isCreateMode
        ? await widget.coordinator.signUpWithEmailPassword(
            email: _emailController.text,
            password: _passwordController.text,
            captchaToken: token,
          )
        : await widget.coordinator.signInWithEmailPassword(
            email: _emailController.text,
            password: _passwordController.text,
            captchaToken: token,
          );
    if (!mounted) {
      return;
    }
    setState(() {
      _busy = false;
      _resetCaptcha();
      if (ok) {
        _passwordController.clear();
      }
    });
  }

  Future<void> _syncNow() async {
    if (_busy) {
      return;
    }
    setState(() => _busy = true);
    await widget.coordinator.syncNow();
    if (!mounted) {
      return;
    }
    setState(() => _busy = false);
  }

  Future<void> _signOut() async {
    if (_busy) {
      return;
    }
    setState(() => _busy = true);
    await widget.coordinator.signOut();
    if (!mounted) {
      return;
    }
    setState(() {
      _busy = false;
      _confirmDelete = false;
    });
  }

  Future<void> _deleteAccount() async {
    if (_busy) {
      return;
    }
    setState(() => _busy = true);
    await widget.coordinator.deleteCloudAccount();
    if (!mounted) {
      return;
    }
    setState(() {
      _busy = false;
      _confirmDelete = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.coordinator,
      builder: (BuildContext context, Widget? child) {
        final SyncCoordinator c = widget.coordinator;
        return _ModalBackdrop(
          onDismiss: c.closeCloudModal,
          child: _ModalCard(
            title: 'Cloud Save & Account',
            onClose: c.closeCloudModal,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _StatusBadgeRow(
                  label: c.shortStatusLabel,
                  status: c.status,
                  lastSyncedAtUtc: c.lastSyncedAtUtc,
                ),
                const SizedBox(height: 10),
                if (!c.isConfigured) ...<Widget>[
                  const _InfoBox(
                    text: 'Your kingdom saves automatically on this device.\n\n'
                        'To enable optional Supabase Cloud Sync in dev builds, '
                        'run with --dart-define-from-file=dart_defines.json.',
                  ),
                ] else if (!c.isSignedIn) ...<Widget>[
                  const Text(
                    'Sign in or create an account to back up your kingdom and '
                    'sync across devices. Playing as a guest always saves locally.',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 10.5,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: _AuthModeTab(
                          label: 'Sign In',
                          selected: !_isCreateMode,
                          onTap: () => _switchAuthMode(false),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: _AuthModeTab(
                          label: 'Create Account',
                          selected: _isCreateMode,
                          onTap: () => _switchAuthMode(true),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const _FieldLabel(text: 'Email Address'),
                  const SizedBox(height: 4),
                  _StyledTextField(
                    controller: _emailController,
                    focusNode: _emailFocus,
                    hint: 'mayor@example.com',
                    keyboardType: TextInputType.emailAddress,
                    autocorrect: false,
                    enableSuggestions: false,
                  ),
                  const SizedBox(height: 8),
                  _FieldLabel(
                    text: _isCreateMode
                        ? 'Password (min 8 characters)'
                        : 'Password',
                  ),
                  const SizedBox(height: 4),
                  _StyledTextField(
                    controller: _passwordController,
                    focusNode: _passwordFocus,
                    hint: _isCreateMode ? 'Create a password' : 'Enter password',
                    obscureText: !_showPassword,
                    autocorrect: false,
                    enableSuggestions: false,
                    trailing: MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: GestureDetector(
                        onTap: () =>
                            setState(() => _showPassword = !_showPassword),
                        child: Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: Text(
                            _showPassword ? 'Hide' : 'Show',
                            style: const TextStyle(
                              color: AppColors.goldHighlight,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (c.requiresCaptcha && c.hcaptchaSiteKey != null) ...<Widget>[
                    const SizedBox(height: 10),
                    (widget.hcaptchaBuilder ??
                        ({
                          required String siteKey,
                          required HCaptchaController controller,
                          required ValueChanged<String?> onTokenChanged,
                          ValueChanged<String>? onError,
                        }) =>
                            HCaptchaWidget(
                              siteKey: siteKey,
                              controller: controller,
                              onTokenChanged: onTokenChanged,
                              onError: onError,
                            ))(
                      siteKey: c.hcaptchaSiteKey!,
                      controller: _captchaController,
                      onTokenChanged: (String? token) {
                        if (!mounted) {
                          return;
                        }
                        setState(() {
                          _captchaToken = token;
                          if (token != null) {
                            _captchaError = null;
                          }
                        });
                      },
                      onError: (String message) {
                        if (!mounted) {
                          return;
                        }
                        setState(() {
                          _captchaToken = null;
                          _captchaError = message;
                        });
                      },
                    ),
                    if (_captchaError != null) ...<Widget>[
                      const SizedBox(height: 6),
                      _InfoBox(text: _captchaError!),
                    ],
                  ],
                  const SizedBox(height: 10),
                  GameActionButton(
                    label: _busy
                        ? (_isCreateMode ? 'Creating…' : 'Signing In…')
                        : (_isCreateMode ? 'Create Account' : 'Sign In'),
                    enabled: !_busy &&
                        (!c.requiresCaptcha || _captchaToken != null),
                    activeColor: _isCreateMode
                        ? AppColors.emeraldBg
                        : AppColors.amberFill,
                    activeTextColor: _isCreateMode
                        ? AppColors.emeraldText
                        : AppColors.amberText,
                    onTap: () => unawaited(_submitAuth()),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Sign in with Apple & Google planned for a future mobile update.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 9.5,
                    ),
                  ),
                ] else ...<Widget>[
                  StatWell(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Text(
                          'Signed in as',
                          style: TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          c.account?.email ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.goldHighlight,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: GameActionButton(
                          label: _busy || c.status == CloudSyncStatus.syncing
                              ? 'Syncing…'
                              : 'Sync Now',
                          enabled: !_busy && c.status != CloudSyncStatus.syncing,
                          activeColor: AppColors.emeraldBg,
                          activeTextColor: AppColors.emeraldText,
                          onTap: () => unawaited(_syncNow()),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: GameActionButton(
                          label: 'Sign Out',
                          enabled: !_busy,
                          activeColor: AppColors.amberFill,
                          activeTextColor: AppColors.amberText,
                          onTap: () => unawaited(_signOut()),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (_confirmDelete) ...<Widget>[
                    const _InfoBox(
                      text: 'Delete your cloud account & cloud save permanently? '
                          'Your local save on this device will NOT be deleted.',
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: GameActionButton(
                            label: 'Cancel',
                            compact: true,
                            enabled: !_busy,
                            activeColor: AppColors.cardBg,
                            activeTextColor: AppColors.textPrimary,
                            onTap: () => setState(() => _confirmDelete = false),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: GameActionButton(
                            label: _busy ? 'Deleting…' : 'Confirm Delete',
                            compact: true,
                            enabled: !_busy,
                            activeColor: const Color(0xFF6B2020),
                            activeTextColor: const Color(0xFFFFCDD2),
                            onTap: () => unawaited(_deleteAccount()),
                          ),
                        ),
                      ],
                    ),
                  ] else ...<Widget>[
                    Center(
                      child: MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: GestureDetector(
                          onTap: () => setState(() => _confirmDelete = true),
                          child: const Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            child: Text(
                              'Delete Cloud Account',
                              style: TextStyle(
                                color: Color(0xFFEF9A9A),
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                decoration: TextDecoration.underline,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
                if (c.statusMessage != null) ...<Widget>[
                  const SizedBox(height: 8),
                  _InfoBox(text: c.statusMessage!),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Side-by-side comparison modal shown whenever local and cloud saves diverge.
class CloudConflictModal extends StatelessWidget {
  /// Creates a cloud conflict picker modal.
  const CloudConflictModal({
    required this.coordinator,
    required this.conflict,
    super.key,
  });

  final SyncCoordinator coordinator;
  final CloudConflictState conflict;

  @override
  Widget build(BuildContext context) {
    final SaveSnapshot local = conflict.localSnapshot;
    final CloudSaveSummary remote = conflict.remoteSummary;
    return _ModalBackdrop(
      onDismiss: () {},
      child: _ModalCard(
        title: 'Choose Save to Keep',
        onClose: null,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const Text(
              'Both this device and your cloud account have newer changes. '
              'Nothing has been overwritten yet.',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 10.5,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: _CompareCard(
                    heading: 'This Device',
                    frontierRank: local.accountMeta.frontierRank,
                    charterStars: local.town.charterStarRank,
                    crownSeals: local.accountMeta.crownSeals,
                    playtimeSec: local.town.elapsedSeconds,
                    savedAtUtc: local.savedAtUtc,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _CompareCard(
                    heading: 'Cloud Save',
                    frontierRank: remote.frontierRank,
                    charterStars: remote.charterStarRank,
                    crownSeals: remote.crownSeals,
                    playtimeSec: remote.playtimeSeconds,
                    savedAtUtc: remote.updatedAtUtc,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                Expanded(
                  child: GameActionButton(
                    label: 'Keep This Device',
                    compact: true,
                    enabled: true,
                    activeColor: AppColors.amberFill,
                    activeTextColor: AppColors.amberText,
                    onTap: () => unawaited(coordinator.resolveConflictKeepLocal()),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: GameActionButton(
                    label: 'Load Cloud Save',
                    compact: true,
                    enabled: true,
                    activeColor: AppColors.emeraldBg,
                    activeTextColor: AppColors.emeraldText,
                    onTap: () => unawaited(coordinator.resolveConflictUseCloud()),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CompareCard extends StatelessWidget {
  const _CompareCard({
    required this.heading,
    required this.frontierRank,
    required this.charterStars,
    required this.crownSeals,
    required this.playtimeSec,
    required this.savedAtUtc,
  });

  final String heading;
  final int frontierRank;
  final int charterStars;
  final int crownSeals;
  final double playtimeSec;
  final DateTime savedAtUtc;

  @override
  Widget build(BuildContext context) {
    final int mins = (playtimeSec / 60.0).floor();
    final DateTime localTime = savedAtUtc.toLocal();
    final String hh = localTime.hour.toString().padLeft(2, '0');
    final String mm = localTime.minute.toString().padLeft(2, '0');
    final String stamp = '${localTime.month}/${localTime.day} $hh:$mm';
    return Container(
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.brassBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            heading,
            style: const TextStyle(
              color: AppColors.goldHighlight,
              fontSize: 11,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 5),
          _CompareRow(label: 'Frontier', value: 'FR $frontierRank'),
          _CompareRow(label: 'Charter', value: '$charterStars★'),
          _CompareRow(label: 'Seals', value: '$crownSeals♛'),
          _CompareRow(label: 'Playtime', value: '${mins}m'),
          _CompareRow(label: 'Saved', value: stamp),
        ],
      ),
    );
  }
}

class _CompareRow extends StatelessWidget {
  const _CompareRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Text(
            label,
            style: const TextStyle(
              color: AppColors.textMuted,
              fontSize: 9.5,
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusBadgeRow extends StatelessWidget {
  const _StatusBadgeRow({
    required this.label,
    required this.status,
    required this.lastSyncedAtUtc,
  });

  final String label;
  final CloudSyncStatus status;
  final DateTime? lastSyncedAtUtc;

  @override
  Widget build(BuildContext context) {
    final Color accent = switch (status) {
      CloudSyncStatus.synced => AppColors.emeraldText,
      CloudSyncStatus.conflict => const Color(0xFFFFAB91),
      CloudSyncStatus.offlinePending => AppColors.amberText,
      CloudSyncStatus.error => const Color(0xFFEF9A9A),
      _ => AppColors.textSecondary,
    };
    String timeText = 'Not synced yet';
    final DateTime? synced = lastSyncedAtUtc;
    if (synced != null) {
      final DateTime local = synced.toLocal();
      final String hh = local.hour.toString().padLeft(2, '0');
      final String mm = local.minute.toString().padLeft(2, '0');
      timeText = 'Last synced $hh:$mm';
    }
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: AppColors.wellBg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: accent.withValues(alpha: 0.65)),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: accent,
              fontSize: 10,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        Text(
          timeText,
          style: const TextStyle(
            color: AppColors.textMuted,
            fontSize: 9.5,
          ),
        ),
      ],
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        color: AppColors.textSecondary,
        fontSize: 10,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

class _AuthModeTab extends StatelessWidget {
  const _AuthModeTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 7),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? AppColors.cardBg : AppColors.wellBg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selected ? AppColors.goldHighlight : AppColors.wellBorder,
              width: selected ? 1.4 : 1.0,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? AppColors.goldHighlight : AppColors.textMuted,
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}

class _StyledTextField extends StatelessWidget {
  const _StyledTextField({
    required this.controller,
    required this.focusNode,
    required this.hint,
    this.keyboardType = TextInputType.text,
    this.obscureText = false,
    this.autocorrect = true,
    this.enableSuggestions = true,
    this.trailing,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String hint;
  final TextInputType keyboardType;
  final bool obscureText;
  final bool autocorrect;
  final bool enableSuggestions;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: focusNode.requestFocus,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: AppColors.wellBg,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: AppColors.brassBorder),
        ),
        child: Row(
          children: <Widget>[
            Expanded(
              child: ValueListenableBuilder<TextEditingValue>(
                valueListenable: controller,
                builder: (
                  BuildContext context,
                  TextEditingValue value,
                  Widget? child,
                ) {
                  return Stack(
                    alignment: Alignment.centerLeft,
                    children: <Widget>[
                      if (value.text.isEmpty)
                        Text(
                          hint,
                          style: const TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 12,
                          ),
                        ),
                      EditableText(
                        controller: controller,
                        focusNode: focusNode,
                        keyboardType: keyboardType,
                        obscureText: obscureText,
                        autocorrect: autocorrect,
                        enableSuggestions: enableSuggestions,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                        cursorColor: AppColors.goldHighlight,
                        backgroundCursorColor: AppColors.wellBg,
                      ),
                    ],
                  );
                },
              ),
            ),
            if (trailing != null) trailing!,
          ],
        ),
      ),
    );
  }
}

class _InfoBox extends StatelessWidget {
  const _InfoBox({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.wellBg,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: AppColors.brassBorder.withValues(alpha: 0.6)),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: AppColors.textSecondary,
          fontSize: 10,
          height: 1.35,
        ),
      ),
    );
  }
}

class _ModalBackdrop extends StatelessWidget {
  const _ModalBackdrop({
    required this.onDismiss,
    required this.child,
  });

  final VoidCallback onDismiss;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xBB0C0907),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onDismiss,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
            child: GestureDetector(
              onTap: () {},
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

class _ModalCard extends StatelessWidget {
  const _ModalCard({
    required this.title,
    required this.onClose,
    required this.child,
  });

  final String title;
  final VoidCallback? onClose;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final double maxHeight = MediaQuery.sizeOf(context).height * 0.88;
    return Container(
      constraints: BoxConstraints(
        maxWidth: 360,
        maxHeight: maxHeight > 180 ? maxHeight : 180,
      ),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.panelBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.brassBorder, width: 1.6),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0xCC000000),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: AppColors.goldHighlight,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              if (onClose != null)
                MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: onClose,
                    child: Container(
                      width: 28,
                      height: 28,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: const Color(0xFF352A21),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        '×',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          height: 1.0,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Flexible(
            child: SingleChildScrollView(
              child: child,
            ),
          ),
        ],
      ),
    );
  }
}
