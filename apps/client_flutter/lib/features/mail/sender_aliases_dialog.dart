import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import 'mail_data.dart';
import '../workspace/motion.dart';

final _plausibleAddress = RegExp(r'^[^\s@<>]+@[^\s@<>]+\.[^\s@<>]+$');

/// Edits the send-as aliases of one account.
///
/// Returns the new alias list when saved, or `null` when cancelled. The
/// provider remains the authority on which aliases it accepts; this dialog
/// only prevents malformed or duplicate entries.
class SenderAliasesDialog extends StatefulWidget {
  const SenderAliasesDialog({super.key, required this.account});

  final MailAccountConfig account;

  @override
  State<SenderAliasesDialog> createState() => _SenderAliasesDialogState();
}

class _AliasRow {
  _AliasRow(MailSenderAlias? alias)
    : address = TextEditingController(text: alias?.address ?? ''),
      name = TextEditingController(text: alias?.displayName ?? '');

  final TextEditingController address;
  final TextEditingController name;

  void dispose() {
    address.dispose();
    name.dispose();
  }
}

class _SenderAliasesDialogState extends State<SenderAliasesDialog> {
  late final List<_AliasRow> rows = [
    for (final alias in widget.account.aliases) _AliasRow(alias),
  ];
  String? error;

  @override
  void initState() {
    super.initState();
    if (rows.isEmpty) rows.add(_AliasRow(null));
  }

  @override
  void dispose() {
    for (final row in rows) {
      row.dispose();
    }
    super.dispose();
  }

  void addRow() => setState(() => rows.add(_AliasRow(null)));

  void removeRow(int index) {
    setState(() {
      rows.removeAt(index).dispose();
      error = null;
    });
  }

  void save() {
    final primary = widget.account.email.trim().toLowerCase();
    final seen = <String>{};
    final aliases = <MailSenderAlias>[];
    for (final row in rows) {
      final address = row.address.text.trim();
      if (address.isEmpty) continue;
      final normalized = address.toLowerCase();
      if (!_plausibleAddress.hasMatch(address)) {
        setState(() => error = context.l10n.aliasesInvalidAddress(address));
        return;
      }
      if (normalized == primary) {
        setState(() => error = context.l10n.aliasesAlreadyPrimary(address));
        return;
      }
      if (!seen.add(normalized)) {
        setState(() => error = context.l10n.aliasesDuplicate(address));
        return;
      }
      final name = row.name.text.trim();
      aliases.add(
        MailSenderAlias(
          address: address,
          displayName: name.isEmpty ? null : name,
        ),
      );
    }
    closeDialog(context, aliases);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(l10n.aliasesTitle(widget.account.displayName)),
      content: SizedBox(
        width: 620,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.aliasesIntro, style: theme.textTheme.bodySmall),
              const SizedBox(height: 16),
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: const Icon(Icons.verified_user_outlined),
                title: Text(widget.account.email),
                subtitle: Text(
                  l10n.aliasesPrimaryAddress(widget.account.displayName),
                ),
              ),
              const Divider(),
              for (var index = 0; index < rows.length; index++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 3,
                        child: TextField(
                          key: Key('alias-address-$index'),
                          controller: rows[index].address,
                          keyboardType: TextInputType.emailAddress,
                          decoration: InputDecoration(
                            labelText: l10n.aliasesAddressLabel,
                            hintText: l10n.aliasesAddressHint,
                            isDense: true,
                          ),
                          onChanged: (_) {
                            if (error != null) setState(() => error = null);
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: TextField(
                          key: Key('alias-name-$index'),
                          controller: rows[index].name,
                          decoration: InputDecoration(
                            labelText: l10n.aliasesDisplayNameLabel,
                            hintText: widget.account.displayName,
                            isDense: true,
                          ),
                        ),
                      ),
                      IconButton(
                        key: Key('alias-remove-$index'),
                        tooltip: l10n.aliasesRemove,
                        onPressed: () => removeRow(index),
                        icon: const Icon(Icons.delete_outline),
                      ),
                    ],
                  ),
                ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  key: const Key('alias-add'),
                  onPressed: addRow,
                  icon: const Icon(Icons.add),
                  label: Text(l10n.aliasesAddAddress),
                ),
              ),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    error!,
                    key: const Key('alias-error'),
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => closeDialog(context),
          child: Text(l10n.aliasesCancel),
        ),
        FilledButton(
          key: const Key('alias-save'),
          onPressed: save,
          child: Text(l10n.aliasesSave),
        ),
      ],
    );
  }
}
