import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../features/meals/meal_models.dart';
import '../ui.dart';

/// Besin veri tabanından seçme listesi (GET /api/me/foods). Besine dokununca
/// seçilen [FoodChoice] ile kapanır.
class FoodPickerScreen extends StatefulWidget {
  const FoodPickerScreen({super.key, required this.api});

  final MealsApi api;

  @override
  State<FoodPickerScreen> createState() => _FoodPickerScreenState();
}

class _FoodPickerScreenState extends State<FoodPickerScreen> {
  final search = TextEditingController();
  Timer? _debounce;
  List<FoodChoice>? _foods;
  String? _error;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load('');
  }

  @override
  void dispose() {
    _debounce?.cancel();
    search.dispose();
    super.dispose();
  }

  void _onChanged(String text) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () => _load(text));
  }

  Future<void> _load(String query) async {
    final request = ++_request;
    setState(() => _error = null);
    try {
      final foods = await widget.api.foods(query.trim());
      // Eski bir aramanın yanıtı yenisinin üstüne yazmasın.
      if (mounted && request == _request) setState(() => _foods = foods);
    } on ApiException catch (failure) {
      if (mounted && request == _request) {
        setState(() => _error = failure.message);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final foods = _foods;
    final error = _error;
    final Widget body;
    if (error != null) {
      body = Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(error),
            TextButton(
              onPressed: () => _load(search.text),
              child: const Text('Tekrar dene'),
            ),
          ],
        ),
      );
    } else if (foods == null) {
      body = const Center(child: CircularProgressIndicator());
    } else if (foods.isEmpty) {
      body = const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Besin bulunamadı. Adı kendin yazarak ekleyebilirsin.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    } else {
      body = ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        itemCount: foods.length,
        separatorBuilder: (_, _) => const Divider(height: 1),
        itemBuilder: (context, index) {
          final item = foods[index];
          return ListTile(
            title: Text(item.name),
            subtitle: Text(
              '1 ${item.portionName} (${quantityLabel(item.portionGrams)} g)'
              ' · ${energyLabel(item.kcalFor(1))} kcal',
              style: const TextStyle(color: muted, fontSize: 12),
            ),
            onTap: () => Navigator.pop(context, item),
          );
        },
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Besin seç')),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
              child: TextField(
                controller: search,
                onChanged: _onChanged,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Besin ara (ör. yoğurt)',
                ),
              ),
            ),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }
}
