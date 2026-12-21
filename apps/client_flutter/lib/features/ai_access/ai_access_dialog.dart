import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app_theme.dart';
import '../../l10n/l10n.dart';
import '../workspace/german_dates.dart';
import '../workspace/motion.dart';
import 'ai_access.dart';

/// Shows the settings of the AI access: whether it is on, which accounts AI
/// clients may read, how to connect them, and what they accessed.
Future<void> showAiAccessDialog(
  BuildContext context, {
  required AiAccessBackend backend,
}) => showMaicentaDialog<void>(
  context: context,
  builder: (_) => AiAccessDialog(backend: backend),
);

class AiAccessDialog extends StatefulWidget {
  const AiAccessDialog({super.key, required this.backend});

  final AiAccessBackend backend;

  @override
  State<AiAccessDialog> createState() => _AiAccessDialogState();
}

enum _SetupClient { codex, claudeCode, claudeDesktop }

class _AiAccessDialogState extends State<AiAccessDialog> {
  AiAccessState? state;
  List<AiAccessLogEntry> log = const [];
  Object? failure;
  bool busy = false;
  bool tokenVisible = false;
  bool portInvalid = false;
  String? copied;
  Timer? copiedReset;
  _SetupClient setupClient = _SetupClient.codex;
  final port = TextEditingController();

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    copiedReset?.cancel();
    port.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final loaded = await widget.backend.load();
      final entries = await widget.backend.loadLog();
      if (!mounted) return;
      setState(() {
        state = loaded;
        log = entries;
        port.text = '${loaded.port}';
      });
    } on Object catch (error) {
      if (mounted) setState(() => failure = error);
    }
  }

  Future<void> _run(Future<AiAccessState> Function() change) async {
    setState(() {
      busy = true;
      failure = null;
    });
    try {
      final changed = await change();
      if (!mounted) return;
      setState(() {
        state = changed;
        port.text = '${changed.port}';
      });
    } on Object catch (error) {
      if (mounted) setState(() => failure = error);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _save({bool? enabled, int? newPort, Set<String>? accountIds}) {
    final current = state!;
    return _run(
      () => widget.backend.save(
        enabled: enabled ?? current.enabled,
        port: newPort ?? current.port,
        accountIds: accountIds ?? current.accountIds,
      ),
    );
  }

  void _savePort() {
    final current = state;
    if (current == null) return;
    final value = int.tryParse(port.text.trim());
    final valid = value != null && value >= 1024 && value <= 65535;
    setState(() => portInvalid = !valid);
    if (valid && value != current.port) unawaited(_save(newPort: value));
  }

  Future<void> _refreshLog() async {
    try {
      final entries = await widget.backend.loadLog();
      if (mounted) setState(() => log = entries);
    } on Object catch (error) {
      if (mounted) setState(() => failure = error);
    }
  }

  Future<void> _clearLog() async {
    try {
      await widget.backend.clearLog();
    } on Object catch (error) {
      if (mounted) setState(() => failure = error);
    }
    await _refreshLog();
  }

  Future<void> _copy(String key, String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    copiedReset?.cancel();
    setState(() => copied = key);
    copiedReset = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => copied = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final current = state;
    return AlertDialog(
      title: Row(
        children: [
          const Icon(Icons.smart_toy_outlined),
          const SizedBox(width: 10),
          Expanded(child: Text(l10n.optionsAiAccess)),
          // Built only while saving: a spinner keeps animating even when
          // it is invisible.
          AnimatedSwitcher(
            duration: Motion.of(context, Motion.fast),
            child: busy
                ? const SizedBox.square(
                    key: ValueKey('busy'),
                    dimension: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const SizedBox.square(dimension: 16),
          ),
        ],
      ),
      content: SizedBox(
        width: 560,
        child: current == null
            ? _loadingOrFailure(context)
            : SingleChildScrollView(child: _settings(context, current)),
      ),
      actions: [
        if (current?.enabled ?? false)
          Tooltip(
            message: l10n.aiAccessDisconnectTooltip,
            child: OutlinedButton.icon(
              key: const Key('ai-access-disconnect'),
              style: OutlinedButton.styleFrom(
                foregroundColor: MaicentaPalette.of(context).danger,
                side: BorderSide(color: MaicentaPalette.of(context).danger),
              ),
              icon: const Icon(Icons.link_off, size: 18),
              label: Text(l10n.aiAccessDisconnect),
              onPressed: busy ? null : () => unawaited(_save(enabled: false)),
            ),
          ),
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.optionsDone),
        ),
      ],
    );
  }

  Widget _loadingOrFailure(BuildContext context) {
    final error = failure;
    if (error == null) {
      return const SizedBox(
        height: 120,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    return Text(
      context.l10n.aiAccessSaveFailed('$error'),
      style: TextStyle(color: MaicentaPalette.of(context).danger),
    );
  }

  Widget _settings(BuildContext context, AiAccessState current) {
    final l10n = context.l10n;
    final palette = MaicentaPalette.of(context);
    final muted = TextStyle(fontSize: 12, color: palette.mutedText);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.aiAccessIntro, style: const TextStyle(fontSize: 13)),
        const SizedBox(height: 8),
        SwitchListTile(
          key: const Key('ai-access-toggle'),
          contentPadding: EdgeInsets.zero,
          secondary: const Icon(Icons.power_settings_new),
          title: Text(l10n.aiAccessEnable),
          subtitle: Text(l10n.aiAccessEnableSubtitle),
          value: current.enabled,
          onChanged: busy ? null : (value) => unawaited(_save(enabled: value)),
        ),
        _StatusLine(state: current),
        if (failure case final error?)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              l10n.aiAccessSaveFailed('$error'),
              key: const Key('ai-access-failure'),
              style: TextStyle(fontSize: 12, color: palette.danger),
            ),
          ),
        const SizedBox(height: 10),
        _Hint(icon: Icons.privacy_tip_outlined, text: l10n.aiAccessWarning),
        _Heading(l10n.aiAccessAccounts),
        for (final account in current.accounts)
          CheckboxListTile(
            key: Key('ai-access-account-${account.id}'),
            dense: true,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(account.name),
            subtitle: account.address.isEmpty ? null : Text(account.address),
            value: current.accountIds.contains(account.id),
            onChanged: busy
                ? null
                : (checked) => unawaited(
                    _save(
                      accountIds: {
                        ...current.accountIds.where((id) => id != account.id),
                        if (checked ?? false) account.id,
                      },
                    ),
                  ),
          ),
        AnimatedSize(
          duration: Motion.of(context, Motion.fast),
          child: current.accountIds.isEmpty
              ? Text(l10n.aiAccessNoAccounts, style: muted)
              : const SizedBox(width: double.infinity),
        ),
        _Heading(l10n.aiAccessConnection),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 120,
              child: Focus(
                onFocusChange: (focused) {
                  if (!focused) _savePort();
                },
                child: TextField(
                  key: const Key('ai-access-port'),
                  controller: port,
                  enabled: !busy,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(
                    isDense: true,
                    labelText: l10n.aiAccessPort,
                    errorText: portInvalid ? l10n.aiAccessPortInvalid : null,
                    errorMaxLines: 2,
                  ),
                  onSubmitted: (_) => _savePort(),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(child: _tokenField(context, current)),
          ],
        ),
        if (current.token.isNotEmpty) ...[
          _Heading(l10n.aiAccessSetup),
          _setup(context, current),
        ],
        _logSection(context),
      ],
    );
  }

  Widget _tokenField(BuildContext context, AiAccessState current) {
    final l10n = context.l10n;
    final token = current.token;
    return Row(
      children: [
        Expanded(
          child: InputDecorator(
            decoration: InputDecoration(
              isDense: true,
              labelText: l10n.aiAccessToken,
            ),
            child: Text(
              token.isEmpty
                  ? '–'
                  : tokenVisible
                  ? token
                  : '•' * 24,
              key: const Key('ai-access-token'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            ),
          ),
        ),
        IconButton(
          key: const Key('ai-access-token-visibility'),
          tooltip: tokenVisible
              ? l10n.aiAccessHideToken
              : l10n.aiAccessShowToken,
          icon: Icon(
            tokenVisible
                ? Icons.visibility_off_outlined
                : Icons.visibility_outlined,
            size: 18,
          ),
          onPressed: token.isEmpty
              ? null
              : () => setState(() => tokenVisible = !tokenVisible),
        ),
        _CopyButton(
          key: const Key('ai-access-copy-token'),
          tooltip: l10n.aiAccessCopyToken,
          copied: copied == 'token',
          onPressed: token.isEmpty ? null : () => _copy('token', token),
        ),
        Tooltip(
          message: l10n.aiAccessRenewTokenTooltip,
          child: TextButton(
            key: const Key('ai-access-renew-token'),
            onPressed: busy || token.isEmpty
                ? null
                : () => unawaited(_run(widget.backend.renewToken)),
            child: Text(l10n.aiAccessRenewToken),
          ),
        ),
      ],
    );
  }

  Widget _setup(BuildContext context, AiAccessState current) {
    final l10n = context.l10n;
    final palette = MaicentaPalette.of(context);
    final (hint, text) = switch (setupClient) {
      _SetupClient.codex => (
        l10n.aiAccessSetupCodex,
        codexAiAccessSetup(current),
      ),
      _SetupClient.claudeCode => (
        l10n.aiAccessSetupClaudeCode,
        claudeCodeAiAccessSetup(current),
      ),
      _SetupClient.claudeDesktop => (
        l10n.aiAccessSetupClaudeDesktop,
        claudeDesktopAiAccessSetup(current),
      ),
    };
    final shown = tokenVisible
        ? text
        : text.replaceAll(current.token, '•' * 12);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<_SetupClient>(
          key: const Key('ai-access-setup-client'),
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(
              value: _SetupClient.codex,
              label: Text('ChatGPT / Codex'),
            ),
            ButtonSegment(
              value: _SetupClient.claudeCode,
              label: Text('Claude Code'),
            ),
            ButtonSegment(
              value: _SetupClient.claudeDesktop,
              label: Text('Claude Desktop'),
            ),
          ],
          selected: {setupClient},
          onSelectionChanged: (selection) =>
              setState(() => setupClient = selection.single),
        ),
        const SizedBox(height: 8),
        Text(hint, style: const TextStyle(fontSize: 12)),
        const SizedBox(height: 6),
        AnimatedSwitcher(
          duration: Motion.of(context, Motion.fast),
          child: Container(
            key: ValueKey(setupClient),
            padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
            decoration: BoxDecoration(
              color: palette.subtle,
              border: Border.all(color: palette.border),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: SelectableText(
                    shown.trimRight(),
                    key: const Key('ai-access-setup-text'),
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11.5,
                    ),
                  ),
                ),
                _CopyButton(
                  key: const Key('ai-access-copy-setup'),
                  tooltip: l10n.aiAccessCopySetup,
                  copied: copied == 'setup',
                  onPressed: () => _copy('setup', text),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          l10n.aiAccessSetupHint,
          style: TextStyle(fontSize: 12, color: palette.mutedText),
        ),
      ],
    );
  }

  Widget _logSection(BuildContext context) {
    final l10n = context.l10n;
    final palette = MaicentaPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: _Heading(l10n.aiAccessLog)),
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: IconButton(
                key: const Key('ai-access-log-refresh'),
                tooltip: l10n.aiAccessLogRefresh,
                icon: const Icon(Icons.refresh, size: 18),
                onPressed: () => unawaited(_refreshLog()),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: TextButton.icon(
                key: const Key('ai-access-log-clear'),
                style: TextButton.styleFrom(foregroundColor: palette.danger),
                icon: const Icon(Icons.delete_outline, size: 18),
                label: Text(l10n.aiAccessLogClear),
                onPressed: log.isEmpty ? null : () => unawaited(_clearLog()),
              ),
            ),
          ],
        ),
        if (log.isEmpty)
          Text(
            l10n.aiAccessLogEmpty,
            style: TextStyle(fontSize: 12, color: palette.mutedText),
          )
        else
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 220),
            child: ListView.builder(
              key: const Key('ai-access-log'),
              shrinkWrap: true,
              itemCount: log.length,
              itemBuilder: (context, index) => _LogRow(entry: log[index]),
            ),
          ),
      ],
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 6),
    child: Text(
      text,
      style: Theme.of(
        context,
      ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
    ),
  );
}

class _Hint extends StatelessWidget {
  const _Hint({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = MaicentaPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: palette.warning.withValues(alpha: 0.12),
        border: Border.all(color: palette.warning.withValues(alpha: 0.5)),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: palette.warning),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 12))),
        ],
      ),
    );
  }
}

class _StatusLine extends StatelessWidget {
  const _StatusLine({required this.state});

  final AiAccessState state;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = MaicentaPalette.of(context);
    final (color, text) = switch (state) {
      AiAccessState(enabled: false) => (
        palette.mutedText,
        l10n.aiAccessStatusOff,
      ),
      AiAccessState(running: true) => (
        const Color(0xFF2E7D32),
        l10n.aiAccessStatusRunning(state.endpoint),
      ),
      _ => (palette.danger, l10n.aiAccessStatusFailed(state.error ?? '')),
    };
    return AnimatedSwitcher(
      duration: Motion.of(context, Motion.fast),
      child: Row(
        key: ValueKey(text),
        children: [
          AnimatedContainer(
            duration: Motion.of(context, Motion.fast),
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: SelectableText(
              text,
              key: const Key('ai-access-status'),
              style: TextStyle(fontSize: 12, color: color),
            ),
          ),
        ],
      ),
    );
  }
}

class _CopyButton extends StatelessWidget {
  const _CopyButton({
    super.key,
    required this.tooltip,
    required this.copied,
    required this.onPressed,
  });

  final String tooltip;
  final bool copied;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: copied ? context.l10n.aiAccessCopied : tooltip,
    onPressed: onPressed,
    icon: AnimatedSwitcher(
      duration: Motion.of(context, Motion.fast),
      transitionBuilder: (child, animation) =>
          ScaleTransition(scale: animation, child: child),
      child: Icon(
        copied ? Icons.check : Icons.copy,
        key: ValueKey(copied),
        size: 16,
        color: copied ? const Color(0xFF2E7D32) : null,
      ),
    ),
  );
}

class _LogRow extends StatelessWidget {
  const _LogRow({required this.entry});

  final AiAccessLogEntry entry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = MaicentaPalette.of(context);
    final action = switch (entry.tool) {
      'list_accounts' => l10n.aiAccessToolListAccounts,
      'list_folders' => l10n.aiAccessToolListFolders,
      'list_messages' => l10n.aiAccessToolListMessages,
      'search_messages' => l10n.aiAccessToolSearch,
      'read_message' => l10n.aiAccessToolRead,
      _ => entry.tool,
    };
    final details = [
      if (entry.detail.isNotEmpty)
        entry.tool == 'search_messages' ? '„${entry.detail}“' : entry.detail,
      if (entry.count case final count?) l10n.aiAccessResults(count),
      ?entry.error,
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 112,
            child: Text(
              formatDateTime(entry.at),
              style: TextStyle(fontSize: 11.5, color: palette.mutedText),
            ),
          ),
          Icon(
            entry.error == null ? Icons.visibility_outlined : Icons.block,
            size: 14,
            color: entry.error == null ? palette.mutedText : palette.danger,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: action,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  if (details.isNotEmpty) TextSpan(text: '  $details'),
                ],
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                color: entry.error == null ? null : palette.danger,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
