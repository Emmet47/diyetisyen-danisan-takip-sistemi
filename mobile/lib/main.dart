import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'core/api_client.dart';
import 'features/appointments/appointment_api.dart';
import 'features/auth/client_auth.dart';
import 'features/auth/kvkk_notice.dart';
import 'features/auth/login_screen.dart';
import 'features/auth/notice_store.dart';
import 'features/meals/meal_models.dart';
import 'features/notifications/notification_api.dart';
import 'screens/appointments.dart';
import 'screens/extra_meal_editor.dart';
import 'screens/meals.dart';
import 'screens/notifications.dart';
import 'screens/progress.dart';
import 'ui.dart';

void main() => runApp(const DanisanTakipApp());

class DanisanTakipApp extends StatelessWidget {
  const DanisanTakipApp({
    super.key,
    this.api = const ApiClient(),
    this.noticeStore = const PreferencesNoticeStore(),
  });

  final ApiClient api;

  /// KVKK onayının saklandığı yer (testlerde bellekte tutulur).
  final NoticeStore noticeStore;

  @override
  Widget build(BuildContext context) {
    final colors = ColorScheme.fromSeed(
      seedColor: teal,
      primary: teal,
      onSurface: ink,
    );
    return MaterialApp(
      title: 'Diyetisyen Danışan Takip',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: colors,
        scaffoldBackgroundColor: canvas,
        appBarTheme: const AppBarTheme(
          backgroundColor: chrome,
          surfaceTintColor: Colors.transparent,
        ),
      ),
      home: _SessionGate(api: api, noticeStore: noticeStore),
    );
  }
}

/// Oturum kapısı: giriş → KVKK aydınlatma metni (hesap başına yalnızca ilk
/// girişte) → danışan ana ekranı.
/// JWT 60 dakika geçerli ve yenileme anahtarı yok: süre dolunca ya da API 401
/// dönünce giriş ekranına dönülür.
class _SessionGate extends StatefulWidget {
  const _SessionGate({required this.api, required this.noticeStore});

  final ApiClient api;
  final NoticeStore noticeStore;

  @override
  State<_SessionGate> createState() => _SessionGateState();
}

class _SessionGateState extends State<_SessionGate> {
  ClientSession? _session;

  /// null: bu hesabın onayı cihazda aranıyor.
  bool? _noticeAccepted;
  bool _expired = false;
  Timer? _expiry;

  void _openSession(ClientSession session) {
    final remaining = session.expiresAt.difference(DateTime.now());
    if (remaining <= Duration.zero) return;
    _expiry?.cancel();
    _expiry = Timer(remaining, () => _closeSession(expired: true));
    setState(() {
      _session = session;
      _noticeAccepted = null;
      _expired = false;
    });
    _checkNotice(session);
  }

  /// Bu hesap metni daha önce onayladıysa tekrar sorulmaz. Saklama okunamazsa
  /// güvenli tarafta kalınır: metin gösterilir.
  Future<void> _checkNotice(ClientSession session) async {
    var accepted = false;
    try {
      accepted = await widget.noticeStore.isAccepted(session.email);
    } on Object {
      accepted = false;
    }
    if (mounted && _session == session) {
      setState(() => _noticeAccepted = accepted);
    }
  }

  Future<void> _acceptNotice(ClientSession session) async {
    setState(() => _noticeAccepted = true);
    try {
      await widget.noticeStore.accept(session.email);
    } on Object {
      // Kaydedilemezse bir sonraki girişte metin yeniden gösterilir.
    }
  }

  void _closeSession({bool expired = false}) {
    _expiry?.cancel();
    if (!mounted) return;
    setState(() {
      _session = null;
      _expired = expired;
    });
  }

  @override
  void dispose() {
    _expiry?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = _session;
    if (session == null) {
      return LoginScreen(
        key: ValueKey(_expired),
        authenticate: (email, password) =>
            signInClient(email, password, api: widget.api),
        forgotPassword: (email) => requestPasswordReset(email, api: widget.api),
        onSignedIn: _openSession,
        expiredNotice: _expired,
      );
    }
    final accepted = _noticeAccepted;
    if (accepted == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (!accepted) {
      return KvkkNoticeScreen(
        onAccepted: () => _acceptNotice(session),
        onCancel: _closeSession,
      );
    }
    return ClientHome(
      key: ValueKey(session.accessToken),
      session: session,
      api: SessionApi(
        api: widget.api,
        token: session.accessToken,
        onUnauthorized: () => _closeSession(expired: true),
      ),
      onLogout: _closeSession,
    );
  }
}

/// Danışan ana ekranı: Bugün, Günlük, Gelişim, Randevular + bildirimler.
class ClientHome extends StatefulWidget {
  const ClientHome({
    super.key,
    required this.session,
    required this.api,
    required this.onLogout,
  });

  final ClientSession session;
  final SessionApi api;
  final VoidCallback onLogout;

  @override
  State<ClientHome> createState() => _ClientHomeState();
}

class _ClientHomeState extends State<ClientHome> {
  late final MealsApi meals = MealsApi(widget.api);
  late final AppointmentApi appointments = AppointmentApi(widget.api);
  late final NotificationApi notifications = NotificationApi(widget.api);
  TodayMeals? today;
  String? error;
  int unread = 0;
  int index = 0;
  int revision = 0;

  @override
  void initState() {
    super.initState();
    _loadToday();
    _loadUnread();
  }

  Future<void> _loadToday() async {
    try {
      final result = await meals.today();
      if (!mounted) return;
      setState(() {
        error = null;
        today = result;
        revision++;
      });
    } on ApiException catch (failure) {
      if (mounted) setState(() => error = failure.message);
    }
  }

  Future<void> _loadUnread() async {
    try {
      final list = await notifications.list();
      if (mounted) {
        setState(() => unread = list.where((item) => !item.isRead).length);
      }
    } on ApiException {
      // Sayaç yüklenemezse rozet gösterilmez; liste ekranı hatayı gösterir.
    }
  }

  Future<void> editMeal(TodayMeal row) async {
    final date = today?.date;
    if (date == null) return;
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => MealEditor(
          api: meals,
          date: date,
          row: row,
          onExtraAdded: _loadToday,
        ),
      ),
    );
    if (saved == true) await _loadToday();
  }

  Future<void> addExtra() async {
    final date = today?.date;
    if (date == null) return;
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => ExtraMealEditor(api: meals, date: date),
      ),
    );
    if (saved == true) await _loadToday();
  }

  Future<void> deleteExtra(ExtraMeal extra) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Yemeği sil'),
        content: Text('"${extra.name}" kaydı silinsin mi?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await meals.deleteExtra(extra.id);
    } on ApiException catch (failure) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failure.message)));
      }
    }
    await _loadToday();
  }

  Future<void> openPlan() => Navigator.push<void>(
    context,
    MaterialPageRoute(builder: (_) => PlanScreen(api: meals)),
  );

  /// Bildirime dokunulursa ekran ilgili sekmenin numarasıyla kapanır.
  Future<void> openNotifications() async {
    final tab = await Navigator.push<int>(
      context,
      MaterialPageRoute(
        builder: (_) => NotificationsScreen(api: notifications),
      ),
    );
    if (tab != null && mounted) setState(() => index = tab);
    await _loadUnread();
  }

  @override
  Widget build(BuildContext context) {
    final current = today;
    final failure = error;
    final Widget mealsPage;
    final Widget diaryPage;
    if (current == null) {
      mealsPage = _Loading(error: failure, retry: _loadToday);
      diaryPage = _Loading(error: failure, retry: _loadToday);
    } else {
      mealsPage = TodayScreen(
        today: current,
        onMealTap: editMeal,
        onOpenPlan: openPlan,
        onRefresh: _loadToday,
        onAddExtra: addExtra,
        onDeleteExtra: deleteExtra,
      );
      diaryPage = DiaryScreen(
        api: meals,
        today: current,
        onMealTap: editMeal,
        revision: revision,
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text('Merhaba, ${widget.session.fullName}'),
        actions: [
          IconButton(
            tooltip: unread > 0
                ? 'Bildirimler, $unread okunmamış'
                : 'Bildirimler',
            onPressed: openNotifications,
            icon: Badge(
              isLabelVisible: unread > 0,
              label: Text('$unread'),
              child: const Icon(Icons.notifications_outlined),
            ),
          ),
          IconButton(
            tooltip: 'Çıkış yap',
            onPressed: widget.onLogout,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: IndexedStack(
          index: index,
          children: [
            mealsPage,
            diaryPage,
            ProgressScreen(api: widget.api),
            AppointmentsScreen(api: appointments),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        backgroundColor: chrome,
        indicatorColor: chromeSelection,
        surfaceTintColor: Colors.transparent,
        selectedIndex: index,
        onDestinationSelected: (value) => setState(() => index = value),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.today_outlined),
            label: 'Bugün',
          ),
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            label: 'Günlük',
          ),
          NavigationDestination(icon: Icon(Icons.show_chart), label: 'Gelişim'),
          NavigationDestination(
            icon: Icon(Icons.event_available_outlined),
            label: 'Randevular',
          ),
        ],
      ),
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading({required this.error, required this.retry});

  final String? error;
  final Future<void> Function() retry;

  @override
  Widget build(BuildContext context) {
    final message = error;
    if (message == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Panel(
          child: Column(
            children: [
              Text(message),
              TextButton(onPressed: retry, child: const Text('Tekrar dene')),
            ],
          ),
        ),
      ],
    );
  }
}
