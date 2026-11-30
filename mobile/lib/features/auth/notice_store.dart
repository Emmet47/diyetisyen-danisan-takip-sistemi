import 'package:shared_preferences/shared_preferences.dart';

/// KVKK aydınlatma metninin okunduğunu cihazda, hesap (e-posta) başına saklar.
/// Metin bir kez onaylanınca aynı hesapla tekrar giriş yapıldığında yeniden
/// sorulmaz. Uygulama silinirse ya da başka bir cihaza girilirse yeniden sorulur.
abstract interface class NoticeStore {
  Future<bool> isAccepted(String account);

  Future<void> accept(String account);
}

class PreferencesNoticeStore implements NoticeStore {
  const PreferencesNoticeStore();

  static String _key(String account) =>
      'kvkk_notice_accepted:${account.trim().toLowerCase()}';

  @override
  Future<bool> isAccepted(String account) async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getBool(_key(account)) ?? false;
  }

  @override
  Future<void> accept(String account) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_key(account), true);
  }
}
