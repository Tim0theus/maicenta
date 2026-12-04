import '../../l10n/l10n.dart';

/// The Rust core refused a profile that a newer MAICENTA version has already
/// migrated (`ApplicationError::ProfileNewerThanApp`). Nothing was changed;
/// installing the current version opens it again.
class NewerProfileFailure {
  const NewerProfileFailure({
    required this.profileSchema,
    required this.supportedSchema,
  });

  final int profileSchema;
  final int supportedSchema;

  /// Matches the core's error text; keep in sync with the `Display` of
  /// `ProfileNewerThanApp` in `core/application`.
  static final _pattern = RegExp(
    r'profile schema (\d+) was written by a newer MAICENTA version; '
    r'this version supports up to schema (\d+)',
  );

  static NewerProfileFailure? tryParse(String message) {
    final match = _pattern.firstMatch(message);
    if (match == null) return null;
    return NewerProfileFailure(
      profileSchema: int.parse(match.group(1)!),
      supportedSchema: int.parse(match.group(2)!),
    );
  }

  /// Title for the startup screen and the import error.
  static String get title => appL10n.newerProfileTitle;

  /// Explanation shown when the profile on this device cannot be opened.
  static String get startupExplanation =>
      appL10n.newerProfileStartupExplanation;

  /// Explanation shown when an imported backup is too new.
  static String get importExplanation => appL10n.newerProfileImportExplanation;

  /// One line for bug reports.
  String get details =>
      appL10n.newerProfileDetails(profileSchema, supportedSchema);
}
