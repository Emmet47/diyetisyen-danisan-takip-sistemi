import '../../core/api_client.dart';

class ClientSession {
  const ClientSession({
    required this.accessToken,
    required this.expiresAt,
    required this.fullName,
    required this.email,
  });

  final String accessToken;
  final DateTime expiresAt;
  final String fullName;

  /// Giriş e-postası (küçük harf); KVKK onayı hesap başına bununla saklanır.
  final String email;
}

Future<ClientSession> signInClient(
  String email,
  String password, {
  ApiClient api = const ApiClient(),
}) async {
  final result = await api.post('/api/auth/login', {
    'email': email,
    'password': password,
  });

  if (result['role'] != 'Client') {
    throw const ApiException('Bu uygulamaya danışan hesabınızla giriş yapın.');
  }
  final token = result['accessToken'];
  final expiration = result['expiresAt'];
  final expiresAt = expiration is String ? DateTime.tryParse(expiration) : null;
  if (token is! String || token.isEmpty || expiresAt == null) {
    throw const ApiException('Sunucu geçerli bir oturum bilgisi döndürmedi.');
  }
  if (!expiresAt.isAfter(DateTime.now())) {
    throw const ApiException('Oturum süresi dolmuş. Yeniden giriş yapın.');
  }
  final profile = await api.get('/api/me/profile', token: token);
  final name = profile['fullName'];
  if (name is! String || name.trim().isEmpty) {
    throw const ApiException('Danışan profili okunamadı.');
  }
  return ClientSession(
    accessToken: token,
    expiresAt: expiresAt,
    fullName: name.trim(),
    email: email.trim().toLowerCase(),
  );
}

/// "Parolamı unuttum" (FR-A3): e-posta kayıtlı olsun olmasın sunucu 202 döner.
/// E-postadaki bağlantı web'deki /reset-password sayfasını açar.
Future<void> requestPasswordReset(
  String email, {
  ApiClient api = const ApiClient(),
}) async {
  await api.send('POST', '/api/auth/forgot-password', body: {'email': email});
}
