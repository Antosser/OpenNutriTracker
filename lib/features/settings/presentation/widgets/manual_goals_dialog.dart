import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:opennutritracker/core/utils/calc/unit_calc.dart';
import 'package:opennutritracker/core/utils/energy_unit_provider.dart';
import 'package:opennutritracker/core/utils/reload_diary_and_trends.dart';
import 'package:opennutritracker/features/home/presentation/bloc/home_bloc.dart';
import 'package:opennutritracker/features/settings/presentation/bloc/settings_bloc.dart';
import 'package:opennutritracker/generated/l10n.dart';
import 'package:provider/provider.dart';

/// Lets the user type their own daily energy, carbs, protein and fat
/// targets. A field left empty keeps that target calculated automatically.
class ManualGoalsDialog extends StatefulWidget {
  final SettingsBloc settingsBloc;
  final HomeBloc homeBloc;

  const ManualGoalsDialog({
    super.key,
    required this.settingsBloc,
    required this.homeBloc,
  });

  @override
  State<ManualGoalsDialog> createState() => _ManualGoalsDialogState();
}

class _ManualGoalsDialogState extends State<ManualGoalsDialog> {
  final _energy = TextEditingController();
  final _carbs = TextEditingController();
  final _protein = TextEditingController();
  final _fat = TextEditingController();
  bool _loaded = false;

  bool get _usesKj =>
      Provider.of<EnergyUnitProvider>(context, listen: false).usesKilojoules;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _energy.dispose();
    _carbs.dispose();
    _protein.dispose();
    _fat.dispose();
    super.dispose();
  }

  String _fmt(double? v) => v == null ? '' : v.round().toString();

  Future<void> _load() async {
    final goals = await widget.settingsBloc.getManualGoals();
    if (!mounted) return;
    setState(() {
      final kcal = goals.kcal;
      _energy.text = _fmt(
        kcal == null ? null : (_usesKj ? UnitCalc.kcalToKj(kcal) : kcal),
      );
      _carbs.text = _fmt(goals.carbs);
      _protein.text = _fmt(goals.protein);
      _fat.text = _fmt(goals.fat);
      _loaded = true;
    });
  }

  double? _parse(TextEditingController c) {
    final v = double.tryParse(c.text.trim());
    return (v == null || v <= 0) ? null : v;
  }

  Future<void> _save() async {
    final energy = _parse(_energy);
    await widget.settingsBloc.setManualGoals(
      kcal: energy == null
          ? null
          : (_usesKj ? UnitCalc.kjToKcal(energy) : energy),
      carbs: _parse(_carbs),
      protein: _parse(_protein),
      fat: _parse(_fat),
    );
    widget.settingsBloc.add(LoadSettingsEvent());
    widget.homeBloc.add(const LoadItemsEvent());
    await widget.settingsBloc.updateTrackedDay(
      await widget.settingsBloc.getCurrentLogicalDay(),
    );
    reloadDiaryAndTrends();
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  Widget _field(
    String id,
    TextEditingController controller,
    String label,
    String unit,
  ) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Semantics(
        identifier: id,
        child: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(
            labelText: label,
            hintText: S.of(context).manualGoalsAutoHint,
            suffixText: unit,
            border: const OutlineInputBorder(),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final energyUnit = context.watch<EnergyUnitProvider>().usesKilojoules
        ? s.kjLabel
        : s.kcalLabel;
    return AlertDialog(
      title: Text(
        s.settingsManualGoalsLabel,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      content: !_loaded
          ? const SizedBox(
              height: 80,
              child: Center(child: CircularProgressIndicator()),
            )
          : SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.manualGoalsHint,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  _field(
                    'manual-goals-energy',
                    _energy,
                    s.manualGoalsEnergyLabel,
                    energyUnit,
                  ),
                  _field(
                    'manual-goals-carbs',
                    _carbs,
                    s.carbsLabel,
                    s.gramUnit,
                  ),
                  _field(
                    'manual-goals-protein',
                    _protein,
                    s.proteinLabel,
                    s.gramUnit,
                  ),
                  _field('manual-goals-fat', _fat, s.fatLabel, s.gramUnit),
                ],
              ),
            ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(s.dialogCancelLabel),
        ),
        Semantics(
          identifier: 'manual-goals-save',
          child: TextButton(
            onPressed: _loaded ? _save : null,
            child: Text(s.dialogOKLabel),
          ),
        ),
      ],
    );
  }
}
