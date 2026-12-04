/// Recognizes the core's "sign in again" errors.
///
/// The Rust core reports a rejected sign-in, for example after the user
/// revoked MAICENTA's access at the provider, as
/// `maicenta:reauthentication-required:<account id>:<detail>`, possibly
/// after a prefix such as the account name in synchronization warnings.
library;

final _marker = RegExp(r'maicenta:reauthentication-required:([^:\s]+):');

/// The id of the account that needs a new sign-in, if [error] reports one.
String? reauthenticationAccountId(String error) =>
    _marker.firstMatch(error)?.group(1);
