import 'package:diyetisyen_danisan_mobil/features/auth/notice_store.dart';
import 'package:diyetisyen_danisan_mobil/main.dart';
import 'package:diyetisyen_danisan_mobil/screens/extra_meal_editor.dart';
import 'package:diyetisyen_danisan_mobil/screens/meals.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fake_backend.dart';

/// KVKK onayını bellekte tutan sahte depo (gerçek uygulamada cihazda saklanır).
class MemoryNoticeStore implements NoticeStore {
  final accepted = <String>{};

  @override
  Future<bool> isAccepted(String account) async => accepted.contains(account);

  @override
  Future<void> accept(String account) async => accepted.add(account);
}

/// Giriş formunu doldurup "Giriş yap"a basar.
Future<void> submitLogin(WidgetTester tester) async {
  await tester.enterText(
    find.byType(TextFormField).first,
    'client@example.test',
  );
  await tester.enterText(find.byType(TextFormField).last, 'test-password');
  final login = find.text('Giriş yap');
  await tester.ensureVisible(login);
  await tester.tap(login);
  await tester.pumpAndSettle();
}

/// Giriş yapar ve KVKK aydınlatma metnini onaylar.
Future<void> signIn(
  WidgetTester tester,
  FakeBackend backend, {
  NoticeStore? store,
}) async {
  await tester.binding.setSurfaceSize(const Size(390, 850));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    DanisanTakipApp(
      api: backend.api,
      noticeStore: store ?? MemoryNoticeStore(),
    ),
  );
  await submitLogin(tester);

  expect(find.text('Kişisel verileriniz'), findsOneWidget);
  await tester.scrollUntilVisible(find.text('Okudum, devam et'), 200);
  await tester.tap(find.text('Okudum, devam et'));
  await tester.pumpAndSettle();
  expect(find.text('Merhaba, Örnek Danışan'), findsOneWidget);
}

void main() {
  testWidgets('Giriş, KVKK metni ve bugünkü öğünler sunucudan gelir', (
    tester,
  ) async {
    final backend = FakeBackend();
    await signIn(tester, backend);

    expect(backend.requests.take(2), [
      'POST /api/auth/login',
      'GET /api/me/profile',
    ]);
    expect(backend.requests, contains('GET /api/me/meals/today'));
    expect(find.text('Kahvaltı'), findsOneWidget);
    expect(find.text('08.00 · Planlı'), findsOneWidget);

    await tester.tap(find.text('Diyet listem'));
    await tester.pumpAndSettle();
    expect(find.text('Deneme planı'), findsOneWidget);
    expect(find.text('Yulaf ezmesi'), findsOneWidget);
    expect(find.text('4 × 1 yemek kaşığı · 40 g'), findsOneWidget);
  });

  testWidgets('KVKK metni hesap başına yalnızca bir kez sorulur', (
    tester,
  ) async {
    final backend = FakeBackend();
    final store = MemoryNoticeStore();
    await signIn(tester, backend, store: store);
    expect(store.accepted, {'client@example.test'});

    // Çıkış yapıp aynı hesapla yeniden girince metin tekrar gösterilmez
    await tester.tap(find.byTooltip('Çıkış yap'));
    await tester.pumpAndSettle();
    expect(find.text('Danışan girişi'), findsOneWidget);
    await submitLogin(tester);
    expect(find.text('Kişisel verileriniz'), findsNothing);
    expect(find.text('Merhaba, Örnek Danışan'), findsOneWidget);
  });

  testWidgets('Onaylanmamış hesapta KVKK metni görünür', (tester) async {
    final backend = FakeBackend();
    await tester.binding.setSurfaceSize(const Size(390, 850));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      DanisanTakipApp(api: backend.api, noticeStore: MemoryNoticeStore()),
    );
    await submitLogin(tester);
    expect(find.text('Kişisel verileriniz'), findsOneWidget);
    expect(find.text('Merhaba, Örnek Danışan'), findsNothing);
  });

  testWidgets('Danışan ölçüm geçmişini görür; 401 gelince girişe döner', (
    tester,
  ) async {
    final backend = FakeBackend();
    await signIn(tester, backend);
    await tester.tap(find.text('Gelişim'));
    await tester.pumpAndSettle();

    expect(find.text('71,65 kg'), findsOneWidget);
    expect(find.text('Hedefe fark 3,65 kg'), findsOneWidget);
    expect(find.textContaining('Kontrol ölçümü'), findsOneWidget);
    await tester.tap(find.text('Bel çevresi'));
    await tester.pumpAndSettle();
    expect(find.text('83 cm'), findsOneWidget);

    backend.measurementStatus = 503;
    await tester.tap(find.byTooltip('Ölçümleri yenile'));
    await tester.pumpAndSettle();
    expect(find.text('Tekrar dene'), findsOneWidget);

    backend
      ..measurementStatus = 200
      ..weight = 71;
    await tester.tap(find.text('Tekrar dene'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kilo'));
    await tester.pumpAndSettle();
    expect(find.text('71 kg'), findsOneWidget);
    expect(find.text('Hedefe fark 3 kg'), findsOneWidget);

    backend.measurementStatus = 401;
    await tester.tap(find.byTooltip('Ölçümleri yenile'));
    await tester.pumpAndSettle();
    expect(find.text('Danışan girişi'), findsOneWidget);
    expect(
      find.text('Oturumunuz sona erdi. Yeniden giriş yapın.'),
      findsOneWidget,
    );
  });

  testWidgets('Öğün "Yedim" olarak kaydedilir ve listede görünür', (
    tester,
  ) async {
    final backend = FakeBackend();
    await signIn(tester, backend);

    await tester.tap(find.text('Kahvaltı'));
    await tester.pumpAndSettle();
    expect(find.text('Öğün kaydı'), findsOneWidget);
    await tester.tap(find.text('Yedim'));
    await tester.pumpAndSettle();

    final save = find.text('Öğünü kaydet');
    await tester.scrollUntilVisible(
      save,
      150,
      scrollable: find
          .descendant(
            of: find.byType(MealEditor),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    // scrollUntilVisible buton oluşunca durur; tam ekrana girmesi için ayrıca kaydır.
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();

    expect(backend.bodies['POST /api/me/meal-logs'], {
      'mealId': 'meal-1',
      'logDate': FakeBackend.today,
      'status': 'Eaten',
      'note': null,
    });
    expect(find.text('08.00 · Yedim'), findsOneWidget);
    expect(find.text('1 / 1 kaydedildi'), findsOneWidget);
  });

  testWidgets('Öğün kayıt ekranından da farklı yemek eklenir', (tester) async {
    final backend = FakeBackend();
    await signIn(tester, backend);

    await tester.tap(find.text('Kahvaltı'));
    await tester.pumpAndSettle();
    expect(find.text('Farklı bir şey mi yedin?'), findsOneWidget);
    await tester.tap(find.text('Farklı yemek ekle'));
    await tester.pumpAndSettle();

    // Not, öğünün adıyla önceden dolu gelir
    expect(find.text('Kahvaltı yerine'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(0), 'Menemen');
    await tester.tap(find.text('Yemeği ekle'));
    await tester.pumpAndSettle();

    expect(backend.bodies['POST /api/me/extra-meals'], {
      'logDate': FakeBackend.today,
      'name': 'Menemen',
      'energyKcal': null,
      'note': 'Kahvaltı yerine',
    });
    expect(find.text('1 farklı yemek eklendi'), findsOneWidget);
  });

  testWidgets('Yemek eklerken besin veri tabanından seçilir', (tester) async {
    final backend = FakeBackend();
    await signIn(tester, backend);

    await tester.tap(find.text('Yemek ekle'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Besin listesinden seç'));
    await tester.pumpAndSettle();

    // Liste veri tabanından gelir; arama süzer
    expect(find.text('Yoğurt'), findsOneWidget);
    expect(find.text('Simit'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'sim');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('Yoğurt'), findsNothing);
    await tester.tap(find.text('Simit'));
    await tester.pumpAndSettle();

    // 1 porsiyonun enerjisi forma dolar; porsiyon adedi enerjiyi değiştirir
    expect(find.text('290'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, '1'), '2');
    await tester.pumpAndSettle();
    expect(find.text('580'), findsOneWidget);

    final add = find.text('Yemeği ekle');
    await tester.scrollUntilVisible(
      add,
      200,
      scrollable: find
          .descendant(
            of: find.byType(ExtraMealEditor),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    await tester.tap(add);
    await tester.pumpAndSettle();
    expect(backend.bodies['POST /api/me/extra-meals'], {
      'logDate': FakeBackend.today,
      'name': 'Simit',
      'energyKcal': 580,
      'note': null,
      'foodItemId': 'food-2',
      'portionCount': 2,
    });
  });

  testWidgets('Danışan planında olmayan yemek ekler, görür ve siler', (
    tester,
  ) async {
    final backend = FakeBackend();
    await signIn(tester, backend);

    expect(find.text('Plan dışı yemekler'), findsOneWidget);
    await tester.tap(find.text('Yemek ekle'));
    await tester.pumpAndSettle();
    expect(find.text('Plan dışı yemek'), findsOneWidget);

    // Adsız kayıt gönderilmez
    await tester.tap(find.text('Yemeği ekle'));
    await tester.pumpAndSettle();
    expect(find.text('Yemeğin adını yaz.'), findsOneWidget);
    expect(backend.requests, isNot(contains('POST /api/me/extra-meals')));

    await tester.enterText(find.byType(TextField).at(0), 'Simit');
    await tester.enterText(find.byType(TextField).at(1), '270');
    await tester.tap(find.text('Yemeği ekle'));
    await tester.pumpAndSettle();

    expect(backend.bodies['POST /api/me/extra-meals'], {
      'logDate': FakeBackend.today,
      'name': 'Simit',
      'energyKcal': 270,
      'note': null,
    });
    // Bugün ekranına döner; yemek listede, enerji "Alınan"a eklenmiş
    expect(find.text('Simit'), findsOneWidget);
    expect(find.text('Plan dışı'), findsOneWidget);
    expect(find.text('270 kcal'), findsOneWidget);
    expect(find.textContaining('270 kcal plan dışı'), findsOneWidget);

    await tester.tap(find.byTooltip('Simit yemeğini sil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sil'));
    await tester.pumpAndSettle();
    expect(backend.requests, contains('DELETE /api/me/extra-meals/extra-1'));
    expect(find.text('Simit'), findsNothing);
  });

  testWidgets('Dolu saatte 409 mesajı görünür, sonra talep gönderilir', (
    tester,
  ) async {
    final backend = FakeBackend()..slotTaken = true;
    await signIn(tester, backend);
    await tester.tap(find.text('Randevular'));
    await tester.pumpAndSettle();

    // 2026-11-18T07:00:00Z = Türkiye saatiyle 10:00
    await tester.scrollUntilVisible(find.text('10:00'), 150);
    await tester.tap(find.text('10:00'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Randevu talep et'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Randevu talep et'));
    await tester.pumpAndSettle();
    expect(
      find.text('Bu saat az önce doldu. Lütfen başka bir saat seç.'),
      findsOneWidget,
    );

    await tester.scrollUntilVisible(find.text('10:00'), 150);
    await tester.tap(find.text('10:00'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Randevu talep et'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Randevu talep et'));
    await tester.pumpAndSettle();
    expect(backend.bodies['POST /api/me/appointments'], {
      'startsAt': '2026-11-18T07:00:00.000Z',
    });
    expect(find.text('Talep edildi'), findsOneWidget);
  });

  testWidgets('Bildirimler listelenir ve izinler sunucuya kaydedilir', (
    tester,
  ) async {
    final backend = FakeBackend();
    await signIn(tester, backend);

    await tester.tap(find.byTooltip('Bildirimler, 1 okunmamış'));
    await tester.pumpAndSettle();
    expect(find.text('Yeni planın hazır'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Ölçüm'), 150);
    await tester.tap(find.text('Ölçüm'));
    await tester.pumpAndSettle();
    expect(backend.bodies['PUT /api/me/notification-settings'], {
      'appointments': true,
      'mealReminders': true,
      'measurements': false,
      'plans': true,
    });
  });

  testWidgets('Bildirime dokununca okundu olur ve ilgili sekme açılır', (
    tester,
  ) async {
    final backend = FakeBackend();
    await signIn(tester, backend);
    await tester.tap(find.text('Randevular'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Bildirimler, 1 okunmamış'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yeni planın hazır'));
    await tester.pumpAndSettle();

    expect(backend.requests, contains('POST /api/notifications/n-1/read'));
    // PlanPublished → Bugün sekmesi
    expect(find.text('Bugünün öğünleri'), findsOneWidget);
  });

  testWidgets('Şifremi unuttum bağlantısı e-postaya gönderilir', (
    tester,
  ) async {
    final backend = FakeBackend();
    await tester.pumpWidget(DanisanTakipApp(api: backend.api));
    await tester.enterText(
      find.byType(TextFormField).first,
      'client@example.test',
    );
    final forgot = find.text('Şifremi unuttum');
    await tester.ensureVisible(forgot);
    await tester.tap(forgot);
    await tester.pumpAndSettle();

    expect(backend.bodies['POST /api/auth/forgot-password'], {
      'email': 'client@example.test',
    });
    expect(
      find.textContaining('sıfırlama bağlantısı gönderildi'),
      findsOneWidget,
    );
  });
}
