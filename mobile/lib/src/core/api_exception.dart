class ApiException implements Exception {
  ApiException(
    this.message, {
    this.statusCode,
    this.code = 'error',
    this.fieldErrors = const {},
  });

  final String message;
  final int? statusCode;
  final String code;
  final Map<String, String> fieldErrors;

  bool get isUnauthorized => statusCode == 401;

  @override
  String toString() => message;
}

/// Thrown when login succeeds but the account requires a 2FA code.
class MfaRequiredException implements Exception {
  MfaRequiredException(this.ticket);
  final String ticket;

  @override
  String toString() => 'Enter the 6-digit code from your authenticator app';
}
