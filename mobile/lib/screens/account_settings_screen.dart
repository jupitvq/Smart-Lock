import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../models/alert_model.dart';
import '../services/app_update_service.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_update_dialog.dart';

class AccountSettingsScreen extends StatefulWidget {
  const AccountSettingsScreen({
    super.key,
    required this.authService,
    required this.themeController,
    required this.alertPrefs,
    required this.useEmulator,
    this.appUpdateService,
    this.updateStatus,
  });

  final AuthService authService;
  final ThemeController themeController;
  final AlertPreferencesController alertPrefs;
  final bool useEmulator;
  final AppUpdateService? appUpdateService;
  final ValueNotifier<AppUpdateCheckResult>? updateStatus;

  @override
  State<AccountSettingsScreen> createState() => _AccountSettingsScreenState();
}

class _AccountSettingsScreenState extends State<AccountSettingsScreen> {
  late final TextEditingController _nameController;
  final TextEditingController _currentPwdController = TextEditingController();
  final TextEditingController _newPwdController = TextEditingController();
  final TextEditingController _confirmPwdController = TextEditingController();

  bool _savingName = false;
  bool _savingPwd = false;
  String? _pwdError;
  late final AppUpdateService _updateService;
  late final ValueNotifier<AppUpdateCheckResult> _updateNotifier;
  bool _ownsUpdateNotifier = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: widget.authService.currentUser?.displayName ?? '',
    );
    _updateService = widget.appUpdateService ?? AppUpdateService();
    if (widget.updateStatus != null) {
      _updateNotifier = widget.updateStatus!;
    } else {
      _ownsUpdateNotifier = true;
      _updateNotifier = ValueNotifier<AppUpdateCheckResult>(
        const AppUpdateCheckResult(status: AppUpdateStatus.idle),
      );
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _currentPwdController.dispose();
    _newPwdController.dispose();
    _confirmPwdController.dispose();
    if (_ownsUpdateNotifier) _updateNotifier.dispose();
    super.dispose();
  }

  Future<void> _handleCheckUpdate() async {
    _updateNotifier.value = const AppUpdateCheckResult(
      status: AppUpdateStatus.checking,
    );
    final res = await _updateService.checkForUpdate();
    if (!mounted) return;
    _updateNotifier.value = res;
    if (res.hasUpdate && res.manifest != null) {
      await showAppUpdateDialog(
        context: context,
        manifest: res.manifest!,
        updateService: _updateService,
      );
    } else if (res.status == AppUpdateStatus.upToDate) {
      _toast('You are on the latest version (v${res.currentVersion})');
    } else if (res.errorMessage != null) {
      _toast(res.errorMessage!);
    }
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(duration: const Duration(seconds: 2), content: Text(msg)),
    );
  }

  Future<void> _saveDisplayName() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      _toast('Display name cannot be empty');
      return;
    }
    setState(() => _savingName = true);
    try {
      await widget.authService.updateDisplayName(name);
      if (mounted) setState(() {});
      _toast('Display name updated to "$name"');
    } catch (e) {
      _toast(e.toString());
    } finally {
      if (mounted) setState(() => _savingName = false);
    }
  }

  Future<void> _changePassword() async {
    final current = _currentPwdController.text;
    final next = _newPwdController.text;
    final confirm = _confirmPwdController.text;

    setState(() => _pwdError = null);
    if (current.isEmpty) {
      setState(() => _pwdError = 'Enter your current password.');
      return;
    }
    if (next.length < 6) {
      setState(() => _pwdError = 'New password must be at least 6 characters.');
      return;
    }
    if (next != confirm) {
      setState(() => _pwdError = 'New passwords do not match.');
      return;
    }

    setState(() => _savingPwd = true);
    try {
      await widget.authService.changePassword(
        currentPassword: current,
        newPassword: next,
      );
      _currentPwdController.clear();
      _newPwdController.clear();
      _confirmPwdController.clear();
      _toast('Password updated successfully');
    } catch (e) {
      if (mounted) setState(() => _pwdError = e.toString());
    } finally {
      if (mounted) setState(() => _savingPwd = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.authService.currentUser;
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final borderColor =
        isDark ? SmartHomeColors.darkBorder : SmartHomeColors.lightBorder;
    final accent =
        isDark ? SmartHomeColors.seedDark : SmartHomeColors.seedLight;

    final displayName = user?.displayName?.trim().isNotEmpty == true
        ? user!.displayName!
        : 'Padlock Operator';
    final initials = (user?.displayName?.trim().isNotEmpty == true
            ? user!.displayName!
            : (user?.email ?? 'OP'))
        .substring(0, 2)
        .toUpperCase();

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 60,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: borderColor),
        ),
        title: const Text('Account Settings'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
        children: [
          // 1. Account Overview Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: accent,
                    foregroundColor:
                        isDark ? const Color(0xFF0F1117) : Colors.white,
                    child: Text(
                      initials,
                      style: textTheme.titleSmall?.copyWith(
                        color: isDark ? const Color(0xFF0F1117) : Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(displayName, style: textTheme.titleMedium),
                        Text(
                          user?.email ?? 'Signed in',
                          style: textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                widget.useEmulator
                                    ? 'Firebase Emulator'
                                    : 'Firebase Auth',
                                style: textTheme.labelSmall?.copyWith(
                                  fontSize: 10.5,
                                  color: accent,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (user != null) ...[
                              const SizedBox(width: 8),
                              InkWell(
                                onTap: () {
                                  Clipboard.setData(
                                    ClipboardData(text: user.uid),
                                  );
                                  _toast('Copied UID');
                                },
                                child: Text(
                                  'Copy UID',
                                  style: textTheme.labelSmall?.copyWith(
                                    fontSize: 11,
                                    color: colorScheme.onSurfaceVariant,
                                    decoration: TextDecoration.underline,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // 2. Operator Profile
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(Symbols.person_rounded, size: 19, color: accent),
                      const SizedBox(width: 8),
                      Text('Operator Profile', style: textTheme.titleSmall),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _nameController,
                    maxLength: 60,
                    decoration: const InputDecoration(
                      labelText: 'Display name',
                      hintText: 'e.g., Alex Operator',
                      counterText: '',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton(
                      onPressed: _savingName ? null : _saveDisplayName,
                      child: _savingName
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text('Save name'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // 3. Change Password
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(Symbols.key_rounded, size: 19, color: accent),
                      const SizedBox(width: 8),
                      Text('Change Password', style: textTheme.titleSmall),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _currentPwdController,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Current password',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _newPwdController,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'New password (min 6 chars)',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _confirmPwdController,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Confirm new password',
                    ),
                  ),
                  if (_pwdError != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      _pwdError!,
                      style: textTheme.bodySmall?.copyWith(
                        color: colorScheme.error,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerRight,
                    child: OutlinedButton(
                      onPressed: _savingPwd ? null : _changePassword,
                      child: _savingPwd
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Update password'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // 4. Appearance & Notification Preferences
          Card(
            child: ValueListenableBuilder<AlertPreferences>(
              valueListenable: widget.alertPrefs,
              builder: (context, prefs, _) {
                return Column(
                  children: [
                    SwitchListTile(
                      value: isDark,
                      onChanged: (_) =>
                          widget.themeController.toggle(brightness),
                      secondary: Icon(
                        isDark
                            ? Symbols.dark_mode_rounded
                            : Symbols.light_mode_rounded,
                        size: 20,
                      ),
                      title: Text(
                        'Dark mode',
                        style: textTheme.titleSmall?.copyWith(fontSize: 13.5),
                      ),
                      subtitle: Text(
                        isDark ? 'Dark theme enabled' : 'Light theme enabled',
                        style: textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                    Divider(height: 1, color: borderColor),
                    SwitchListTile(
                      value: prefs.security,
                      onChanged: (v) => widget.alertPrefs
                          .update(prefs.copyWith(security: v)),
                      title: Text(
                        'Security alerts',
                        style: textTheme.titleSmall?.copyWith(fontSize: 13.5),
                      ),
                      subtitle: Text(
                        'Wrong PIN attempts & shackle tamper shocks',
                        style: textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                    Divider(height: 1, color: borderColor),
                    SwitchListTile(
                      value: prefs.offline,
                      onChanged: (v) =>
                          widget.alertPrefs.update(prefs.copyWith(offline: v)),
                      title: Text(
                        'Offline padlock alerts',
                        style: textTheme.titleSmall?.copyWith(fontSize: 13.5),
                      ),
                      subtitle: Text(
                        'Notify when a padlock disconnects from gateway',
                        style: textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                    Divider(height: 1, color: borderColor),
                    SwitchListTile(
                      value: prefs.battery,
                      onChanged: (v) =>
                          widget.alertPrefs.update(prefs.copyWith(battery: v)),
                      title: Text(
                        'Low battery alerts (<20%)',
                        style: textTheme.titleSmall?.copyWith(fontSize: 13.5),
                      ),
                      subtitle: Text(
                        'Warn on depleted or low padlock cells',
                        style: textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                    Divider(height: 1, color: borderColor),
                    SwitchListTile(
                      value: prefs.system,
                      onChanged: (v) =>
                          widget.alertPrefs.update(prefs.copyWith(system: v)),
                      title: Text(
                        'System & firmware notices',
                        style: textTheme.titleSmall?.copyWith(fontSize: 13.5),
                      ),
                      subtitle: Text(
                        'Weak signal warnings & pending OTA updates',
                        style: textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 14),

          // 5. App Version & Auto-Update Checker
          ValueListenableBuilder<AppUpdateCheckResult>(
            valueListenable: _updateNotifier,
            builder: (context, updateRes, _) {
              final isChecking = updateRes.status == AppUpdateStatus.checking;
              final hasUpdate = updateRes.hasUpdate;
              final statusLabel = switch (updateRes.status) {
                AppUpdateStatus.checking => 'Checking...',
                AppUpdateStatus.updateAvailable =>
                  'v${updateRes.manifest?.latestVersion} available',
                AppUpdateStatus.upToDate => 'Up to date',
                AppUpdateStatus.error => 'Check failed',
                AppUpdateStatus.idle => 'Auto-check on',
              };
              final statusBg = hasUpdate
                  ? (isDark
                      ? SmartHomeColors.unlockedDarkBg
                      : SmartHomeColors.unlockedLightBg)
                  : (isDark
                      ? SmartHomeColors.lockedDarkBg
                      : SmartHomeColors.lockedLightBg);
              final statusFg = hasUpdate
                  ? (isDark
                      ? SmartHomeColors.unlockedDarkFg
                      : SmartHomeColors.unlockedLightFg)
                  : (isDark
                      ? SmartHomeColors.lockedDarkFg
                      : SmartHomeColors.lockedLightFg);

              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Symbols.system_update_rounded,
                            size: 20,
                            color: accent,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'App Updates',
                                  style: textTheme.titleSmall,
                                ),
                                Text(
                                  'Installed v${_updateService.currentVersion} (Build ${_updateService.currentBuildNumber})',
                                  style: textTheme.bodySmall?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: statusBg,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              statusLabel,
                              style: textTheme.labelSmall?.copyWith(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: statusFg,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        hasUpdate
                            ? 'A new Android release is available with the latest features and fixes.'
                            : 'Checks Firebase Hosting manifest automatically at launch for new GitHub Release APKs.',
                        style: textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          fontSize: 11.5,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          FilledButton.tonalIcon(
                            onPressed: isChecking ? null : _handleCheckUpdate,
                            icon: isChecking
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Symbols.refresh_rounded, size: 17),
                            label: Text(
                              isChecking ? 'Checking...' : 'Check for Updates',
                            ),
                          ),
                          if (hasUpdate && updateRes.manifest != null)
                            FilledButton.icon(
                              onPressed: () => showAppUpdateDialog(
                                context: context,
                                manifest: updateRes.manifest!,
                                updateService: _updateService,
                              ),
                              icon: const Icon(
                                Symbols.download_rounded,
                                size: 17,
                              ),
                              label: const Text('Install Update'),
                            )
                          else
                            OutlinedButton.icon(
                              onPressed: () => showAppUpdateDialog(
                                context: context,
                                manifest:
                                    AppUpdateService.samplePreviewManifest(),
                                updateService: _updateService,
                                isPreview: true,
                              ),
                              icon: const Icon(
                                Symbols.visibility_rounded,
                                size: 16,
                              ),
                              label: const Text('Preview Prompt'),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 18),

          // 6. Sign Out
          SizedBox(
            height: 46,
            child: OutlinedButton.icon(
              onPressed: () async {
                Navigator.of(context).pop();
                await widget.authService.signOut();
              },
              style: OutlinedButton.styleFrom(
                foregroundColor: colorScheme.error,
                side: BorderSide(color: colorScheme.error.withValues(alpha: 0.4)),
              ),
              icon: const Icon(Symbols.logout_rounded, size: 18),
              label: const Text('Sign Out'),
            ),
          ),
        ],
      ),
    );
  }
}
