/// Reading and writing the recipient lists of mail headers and of the
/// composer's address fields.
library;

/// Extracts the bare address from `Name <address>` or returns the input.
String recipientAddress(String recipient) {
  final match = RegExp(r'<([^<>]+)>').firstMatch(recipient);
  return (match?.group(1) ?? recipient).trim();
}

/// Splits a header or input list of recipients at commas and semicolons.
///
/// Display names may contain a comma themselves
/// (`Beckmann, Timm <timm@example.org>`); a part without an address is
/// joined with the following `Name <address>` part instead of becoming a
/// recipient of its own.
List<String> parseRecipientList(String value) {
  final parts = value
      .split(RegExp(r'[,;]'))
      .map((recipient) => recipient.trim())
      .where((recipient) => recipient.isNotEmpty)
      .toList();
  final namedAddress = RegExp(r'^[^<@]+<[^<>]+>$');
  final recipients = <String>[];
  for (var index = 0; index < parts.length; index++) {
    final part = parts[index];
    final next = index + 1 < parts.length ? parts[index + 1] : null;
    if (!part.contains('@') &&
        !part.contains('<') &&
        next != null &&
        namedAddress.hasMatch(next)) {
      parts[index + 1] = '$part, $next';
      continue;
    }
    recipients.add(part);
  }
  return List.unmodifiable(recipients);
}

/// The display name of a `Name <address>` recipient, without quotes.
String recipientName(String recipient) {
  final bracket = recipient.indexOf('<');
  if (bracket <= 0) return '';
  return recipient.substring(0, bracket).trim().replaceAll('"', '').trim();
}
