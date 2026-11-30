import 'package:material_ui/material_ui.dart';

import '../core/api_client.dart';
import '../features/meals/meal_models.dart';
import '../core/format.dart';
import '../ui.dart';
import 'food_picker_screen.dart';

/// Planda olmayan bir yemek ekler (POST /api/me/extra-meals). Diyetisyen de görür.
class ExtraMealEditor extends StatefulWidget {
  const ExtraMealEditor({
    super.key,
    required this.api,
    required this.date,
    this.initialNote,
  });

  final MealsApi api;

  /// Kayıt ekranından açılırsa notu önceden doldurur (ör. "Kahvaltı yerine").
  final String? initialNote;

  /// Bugünün tarihi (sunucudan); "Dün" bundan bir gün öncedir.
  final DateTime date;

  @override
  State<ExtraMealEditor> createState() => _ExtraMealEditorState();
}

class _ExtraMealEditorState extends State<ExtraMealEditor> {
  final name = TextEditingController();
  final kcal = TextEditingController();
  late final note = TextEditingController(text: widget.initialNote);
  final portions = TextEditingController(text: '1');
  late DateTime day = widget.date;
  FoodChoice? food;
  bool busy = false;
  String? error;

  @override
  void dispose() {
    name.dispose();
    kcal.dispose();
    note.dispose();
    portions.dispose();
    super.dispose();
  }

  /// Veri tabanından besin seçtirir; ad ve porsiyona göre kcal forma dolar.
  Future<void> pickFood() async {
    final choice = await Navigator.push<FoodChoice>(
      context,
      MaterialPageRoute(builder: (_) => FoodPickerScreen(api: widget.api)),
    );
    if (choice == null || !mounted) return;
    setState(() {
      food = choice;
      name.text = choice.name;
      portions.text = '1';
      error = null;
    });
    updateEnergy();
  }

  /// Seçili besin ve porsiyon adedine göre enerji alanını doldurur.
  void updateEnergy() {
    final selected = food;
    final count = double.tryParse(portions.text.trim().replaceAll(',', '.'));
    if (selected == null || count == null || count <= 0) return;
    kcal.text = selected.kcalFor(count).round().toString();
  }

  Future<void> save() async {
    if (busy) return;
    final title = name.text.trim();
    if (title.isEmpty) {
      setState(() => error = 'Yemeğin adını yaz.');
      return;
    }
    double? energy;
    final raw = kcal.text.trim().replaceAll(',', '.');
    if (raw.isNotEmpty) {
      energy = double.tryParse(raw);
      if (energy == null || energy < 0 || energy > 5000) {
        setState(() => error = 'Enerji 0 ile 5000 kcal arasında olmalı.');
        return;
      }
    }
    final selected = food;
    final count = double.tryParse(portions.text.trim().replaceAll(',', '.'));
    if (selected != null && (count == null || count <= 0 || count > 100)) {
      setState(() => error = 'Porsiyon adedi 0 ile 100 arasında olmalı.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.api.addExtra(
        date: day,
        name: title,
        energyKcal: energy,
        note: note.text.trim().isEmpty ? null : note.text.trim(),
        foodId: selected?.id,
        portions: selected == null ? null : count,
      );
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (failure) {
      if (mounted) setState(() => error = failure.message);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final heading = Theme.of(context).textTheme.titleMedium;
    final failure = error;
    final yesterday = widget.date.subtract(const Duration(days: 1));
    return Scaffold(
      appBar: AppBar(title: const Text('Plan dışı yemek')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const ScreenHeading(
              'PLAN DIŞI',
              'Yemek ekle',
              subtitle: 'Planında olmayan yemeği ekle; diyetisyenin de görür.',
            ),
            const SizedBox(height: 12),
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  OutlinedButton.icon(
                    onPressed: busy ? null : pickFood,
                    icon: const Icon(Icons.search),
                    label: const Text('Besin listesinden seç'),
                  ),
                  if (food case final selected?) ...[
                    const SizedBox(height: 10),
                    Text(
                      '${selected.name} · 1 ${selected.portionName} = '
                      '${quantityLabel(selected.portionGrams)} g · '
                      '${energyLabel(selected.kcalFor(1))} kcal',
                      style: const TextStyle(color: teal, fontSize: 12),
                    ),
                    TextField(
                      controller: portions,
                      enabled: !busy,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) => updateEnergy(),
                      decoration: InputDecoration(
                        labelText: 'Kaç ${selected.portionName}?',
                        border: InputBorder.none,
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: busy
                            ? null
                            : () => setState(() => food = null),
                        child: const Text('Seçimi kaldır'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            Panel(
              child: TextField(
                controller: name,
                maxLength: 100,
                enabled: !busy,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Ne yedin? (ör. Simit, 1 dilim pizza)',
                  border: InputBorder.none,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Panel(
              child: TextField(
                controller: kcal,
                enabled: !busy,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Tahmini enerji, kcal (isteğe bağlı)',
                  border: InputBorder.none,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Panel(
              child: TextField(
                controller: note,
                maxLines: 2,
                maxLength: 500,
                enabled: !busy,
                decoration: const InputDecoration(
                  labelText: 'Not ekle (isteğe bağlı)',
                  border: InputBorder.none,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Hangi gün?', style: heading),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    children: [
                      ChoiceChip(
                        label: const Text('Bugün'),
                        selected: day == widget.date,
                        onSelected: busy
                            ? null
                            : (_) => setState(() => day = widget.date),
                      ),
                      ChoiceChip(
                        label: const Text('Dün'),
                        selected: day == yesterday,
                        onSelected: busy
                            ? null
                            : (_) => setState(() => day = yesterday),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (failure != null) ...[
              const SizedBox(height: 12),
              Text(
                failure,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 12),
            Align(
              child: FilledButton(
                onPressed: busy ? null : save,
                child: busy
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Yemeği ekle'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
