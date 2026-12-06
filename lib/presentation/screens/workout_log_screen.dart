import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:formeo/core/constants/colors.dart';
import 'package:formeo/ui/widgets/action_dialog.dart';
import 'package:formeo/domain/entities/schedule.dart';
import 'package:formeo/domain/entities/workout_log.dart';
import 'package:formeo/domain/entities/quick_workout_plan.dart';
import 'package:formeo/domain/repositories/workout_log_repository.dart';

/// Экран фиксации прогресса клиента прямо во время тренировки.
/// Открывается с карточки подтверждённой тренировки на дашборде
/// (см. TodayScheduleScreen) или из истории клиента.
class WorkoutLogScreen extends StatefulWidget {
  final Schedule schedule;

  const WorkoutLogScreen({super.key, required this.schedule});

  @override
  State<WorkoutLogScreen> createState() => _WorkoutLogScreenState();
}

/// Локальное редактируемое состояние одного подхода — контроллеры полей
/// живут здесь, а не в WorkoutLogSet, чтобы не пересоздавать TextField
/// при каждом изменении текста.
class _EditableSet {
  final int setNumber;
  final TextEditingController repsController;
  final TextEditingController weightController;
  String? savedSetId; // id уже сохранённой строки в workout_log_sets, если есть

  _EditableSet({
    required this.setNumber,
    String? initialReps,
    String? initialWeight,
    this.savedSetId,
  })  : repsController = TextEditingController(text: initialReps),
        weightController = TextEditingController(text: initialWeight);

  void dispose() {
    repsController.dispose();
    weightController.dispose();
  }
}

class _WorkoutLogScreenState extends State<WorkoutLogScreen> {
  final _repo = GetIt.instance<WorkoutLogRepository>();

  bool _loading = true;
  bool _saving = false;
  String? _error;

  WorkoutLog? _workoutLog;
  List<QuickPlanExercise> _exercises = [];
  final Map<String, List<_EditableSet>> _setsByExercise = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final sets in _setsByExercise.values) {
      for (final s in sets) {
        s.dispose();
      }
    }
    super.dispose();
  }

  Future<void> _load() async {
    final s = widget.schedule;
    final quickPlanId = s.quickPlanId;
    final dayOfWeek = s.quickPlanDayOfWeek;

    if (quickPlanId == null || dayOfWeek == null) {
      setState(() {
        _loading = false;
        _error = 'Эта тренировка не привязана к дню программы';
      });
      return;
    }

    try {
      final log = await _repo.getOrCreateWorkoutLog(
        trainerId: s.trainerId,
        clientId: s.clientId,
        bookingId: s.id,
        quickPlanId: quickPlanId,
        dayOfWeek: dayOfWeek,
        performedAt: s.scheduledAt.toLocal(),
      );

      final exercises = await _repo.getPlanExercisesForDay(quickPlanId, dayOfWeek);
      final existingSets = await _repo.getWorkoutLogSets(log.id);

      final byExercise = <String, List<_EditableSet>>{};
      for (final ex in exercises) {
        final exerciseId = ex.id;
        if (exerciseId == null) continue;
        final rows = <_EditableSet>[];
        for (var setNumber = 1; setNumber <= ex.workSets; setNumber++) {
          final existing = existingSets.where(
                (e) => e.quickPlanExerciseId == exerciseId && e.setNumber == setNumber,
          );
          if (existing.isNotEmpty) {
            final e = existing.first;
            rows.add(_EditableSet(
              setNumber: setNumber,
              initialReps: e.repsActual?.toString(),
              initialWeight: e.weightActual?.toString(),
              savedSetId: e.id,
            ));
          } else {
            rows.add(_EditableSet(setNumber: setNumber));
          }
        }
        byExercise[exerciseId] = rows;
      }

      if (!mounted) return;
      setState(() {
        _workoutLog = log;
        _exercises = exercises;
        _setsByExercise
          ..clear()
          ..addAll(byExercise);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Ошибка загрузки: $e';
      });
    }
  }

  Future<bool> _persistAllSets() async {
    final log = _workoutLog;
    if (log == null) return false;

    try {
      for (final entry in _setsByExercise.entries) {
        final exerciseId = entry.key;
        for (final row in entry.value) {
          // Сохраняем только те строки, где тренер что-то заполнил —
          // пустые заготовки не засоряют базу.
          final reps = int.tryParse(row.repsController.text.trim());
          final weight = double.tryParse(row.weightController.text.trim().replaceAll(',', '.'));
          if (reps == null && weight == null && row.savedSetId == null) {
            continue;
          }
          final saved = await _repo.upsertWorkoutLogSet(WorkoutLogSet(
            id: row.savedSetId,
            workoutLogId: log.id,
            quickPlanExerciseId: exerciseId,
            setNumber: row.setNumber,
            repsActual: reps,
            weightActual: weight,
          ));
          row.savedSetId = saved.id;
        }
      }
      return true;
    } catch (e) {
      if (!mounted) return false;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Ошибка сохранения: $e')),
      );
      return false;
    }
  }

  Future<void> _onSave({required bool complete}) async {
    setState(() => _saving = true);
    final ok = await _persistAllSets();
    if (ok && complete && _workoutLog != null) {
      try {
        await _repo.completeWorkoutLog(_workoutLog!.id);
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Подходы сохранены, но не удалось завершить тренировку: $e')),
          );
        }
      }
    }

    if (!mounted) return;
    setState(() => _saving = false);

    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(complete ? 'Тренировка завершена' : 'Прогресс сохранён')),
      );
      if (complete) Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dayLabel = _exercises.isNotEmpty
        ? _exercises.first.displayDayLabel
        : (widget.schedule.quickPlanDayOfWeek != null
        ? 'День ${widget.schedule.quickPlanDayOfWeek! + 1}'
        : '');

    return Scaffold(
      appBar: AppBar(
        title: Text(dayLabel.isNotEmpty ? 'Тренировка · $dayLabel' : 'Тренировка'),
        backgroundColor: AppColors.colorBlue,
        foregroundColor: AppColors.colorWhite,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(_error!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.colorWhite, fontSize: 15)),
        ),
      )
          : ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        itemCount: _exercises.length + 1,
        itemBuilder: (context, index) => index == 0
            ? _buildProgress()
            : _buildExerciseCard(_exercises[index - 1]),
      ),
      bottomNavigationBar: (_loading || _error != null)
          ? null
          : Container(
        decoration: BoxDecoration(
          color: AppColors.colorBlue,
          border: Border(
            top: BorderSide(color: AppColors.colorWhite.withValues(alpha: 0.1)),
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  flex: 2,
                  child: OutlinedButton(
                    onPressed: _saving ? null : () => _onSave(complete: false),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                      foregroundColor: AppColors.colorWhite,
                      side: BorderSide(
                          color: AppColors.colorWhite.withValues(alpha: 0.6)),
                      textStyle: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w600),
                    ),
                    child: const Text('Сохранить'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 3,
                  child: ElevatedButton(
                    onPressed: _saving ? null : _onFinishPressed,
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                      backgroundColor: AppColors.colorCta,
                      foregroundColor: AppColors.colorWhite,
                      textStyle: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                    child: _saving
                        ? const SizedBox(
                      height: 20, width: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: AppColors.colorWhite),
                    )
                        : const Text('Завершить тренировку'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static const _muted = Color(0xFFD1D5DB);
  static const _done = Color(0xFF4ADE80);

  bool _isFilled(_EditableSet r) =>
      r.repsController.text.trim().isNotEmpty ||
          r.weightController.text.trim().isNotEmpty;

  /// Если часть подходов пуста — спрашиваем, точно ли завершать.
  Future<void> _onFinishPressed() async {
    final all = _setsByExercise.values.expand((e) => e).toList();
    final filled = all.where(_isFilled).length;
    if (filled < all.length) {
      final ok = await showActionDialog<bool>(
        context: context,
        title: 'Завершить тренировку?',
        message: filled == 0
            ? 'Ни один подход не заполнен.'
            : 'Заполнено $filled из ${all.length} подходов. '
            'Пустые подходы сохранены не будут.',
        options: const [
          ActionDialogOption(
            value: true,
            label: 'Завершить',
            icon: Icons.check,
            tone: ActionTone.primary,
          ),
        ],
        backLabel: 'Продолжить заполнение',
      );
      if (ok != true || !mounted) return;
    }
    await _onSave(complete: true);
  }

  /// «Заполнено 4 из 12 подходов» — чтобы тренер видел, сколько осталось.
  Widget _buildProgress() {
    final all = _setsByExercise.values.expand((e) => e).toList();
    final total = all.length;
    final filled = all.where(_isFilled).length;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Заполнено $filled из $total подходов',
            style: const TextStyle(
                fontSize: 14, fontWeight: FontWeight.w600, color: _muted),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: total == 0 ? 0 : filled / total,
              minHeight: 6,
              color: _done,
              backgroundColor: AppColors.colorWhite.withValues(alpha: 0.15),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExerciseCard(QuickPlanExercise exercise) {
    final rows = _setsByExercise[exercise.id] ?? [];

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: AppColors.colorLightBlue,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              exercise.customName,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 17,
                color: AppColors.colorWhite,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Цель: ${exercise.workSets} × ${exercise.reps}',
              style: const TextStyle(fontSize: 14, color: _muted),
            ),
            const SizedBox(height: 12),
            // Подписи колонок — один раз на упражнение, а не в каждой строке
            Row(
              children: const [
                SizedBox(width: 44),
                Expanded(
                  child: Center(
                    child: Text('Повторения',
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: _muted)),
                  ),
                ),
                SizedBox(width: 8),
                Expanded(
                  child: Center(
                    child: Text('Вес, кг',
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: _muted)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ...rows.map((row) => _buildSetRow(row, exercise)),
          ],
        ),
      ),
    );
  }

  Widget _buildSetRow(_EditableSet row, QuickPlanExercise exercise) {
    final done = _isFilled(row);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: done
                  ? _done
                  : AppColors.colorWhite.withValues(alpha: 0.12),
            ),
            child: done
                ? const Icon(Icons.check, size: 18, color: AppColors.colorBlue)
                : Text('${row.setNumber}',
                style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.colorWhite)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _numField(
              controller: row.repsController,
              hint: '${exercise.reps}',
              keyboardType: TextInputType.number,
              action: TextInputAction.next,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _numField(
              controller: row.weightController,
              hint: 'кг',
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              action: TextInputAction.done,
            ),
          ),
        ],
      ),
    );
  }

  /// Крупное поле для ввода посреди тренировки: 48 px, цифры 18 px по центру.
  Widget _numField({
    required TextEditingController controller,
    required String hint,
    required TextInputType keyboardType,
    required TextInputAction action,
  }) {
    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: c, width: w),
    );
    return SizedBox(
      height: 48,
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        textInputAction: action,
        textAlign: TextAlign.center,
        onChanged: (_) => setState(() {}),
        style: const TextStyle(
            fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.colorBlue),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(
              fontSize: 15, fontWeight: FontWeight.w400, color: AppColors.colorGrey),
          filled: true,
          fillColor: AppColors.colorWhite,
          contentPadding:
          const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          border: border(AppColors.colorGrey),
          enabledBorder: border(AppColors.colorGrey),
          focusedBorder: border(AppColors.colorCta, 2),
        ),
      ),
    );
  }
}