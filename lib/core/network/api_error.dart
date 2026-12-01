class ApiError implements Exception {
  const ApiError({
    required this.status,
    required this.code,
    required this.message,
    this.details,
  });

  final int status;
  final String code;
  final String message;
  final Object? details;

  bool get isUnauthorized => status == 401;

  @override
  String toString() => 'ApiError($status, $code): $message';
}
