import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:formeo/core/constants/colors.dart';

// Диалоги переноса тренировки для расписания и дашборда.
// Оформлены под ТЁМНУЮ поверхность (colorLightBlue = #2A4066), как action_dialog.dart.
// Все стили заданы явно, чтобы не зависеть от глобальных textButtonTheme / inputDecorationTheme.

const _muted = Color(0xFFD1D5DB);
const _danger = Color(0xFFFCA5A5);

ButtonStyle _cancelStyle() => TextButton.styleFrom(
  backgroundColor: Colors.transparent,
  foregroundColor: _muted,
  minimumSize: const Size(0, 48),
  padding: const EdgeInsets.symmetric(horizontal: 16),
  textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
);

ButtonStyle _confirmStyle() => FilledButton.styleFrom(
  backgroundColor: AppColors.colorWhite,
  foregroundColor: AppColors.colorBlue,
  minimumSize: const Size(0, 48),
  padding: const EdgeInsets.symmetric(horizontal: 20),
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
  textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
);

AlertDialog _darkDialog({
  required String title,
  required Widget content,
  required List<Widget> actions,
}) {
  return AlertDialog(
    backgroundColor: AppColors.colorLightBlue,
    surfaceTintColor: Colors.transparent,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
    contentPadding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
    actionsPadding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
    title: Text(
      title,
      style: const TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: AppColors.colorWhite,
      ),
    ),
    content: content,
    actions: actions,
  );
}

String _two(int v) => v.toString().padLeft(2, '0');

// ─────────────────────────────────────────────────────────────────────────────
// Причина переноса (обязательна, если до тренировки < 24 ч)
// ─────────────────────────────────────────────────────────────────────────────

Future<String?> showRescheduleReasonDialog(BuildContext context) {
  return showDialog<String>(
    context: context,
    builder: (_) => const _ReasonDialog(),
  );
}

class _ReasonDialog extends StatefulWidget {
  const _ReasonDialog();

  @override
  State<_ReasonDialog> createState() => _ReasonDialogState();
}

class _ReasonDialogState extends State<_ReasonDialog> {
  final _controller = TextEditingController();
  bool _showError = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final reason = _controller.text.trim();
    if (reason.isEmpty) {
      setState(() => _showError = true);
      return;
    }
    Navigator.pop(context, reason);
  }

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: c, width: w),
    );

    return _darkDialog(
      title: 'Причина переноса',
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'До тренировки менее 24 часов — укажите причину переноса. '
                  'Клиент увидит её в уведомлении.',
              style: TextStyle(fontSize: 14, height: 1.4, color: _muted),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _controller,
              autofocus: true,
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
              onChanged: (_) {
                if (_showError) setState(() => _showError = false);
              },
              style: const TextStyle(fontSize: 16, color: AppColors.colorWhite),
              decoration: InputDecoration(
                hintText: 'Например: заболел, форс-мажор…',
                hintStyle: TextStyle(
                    fontSize: 15,
                    color: AppColors.colorWhite.withValues(alpha: 0.55)),
                errorText: _showError ? 'Укажите причину' : null,
                errorStyle: const TextStyle(fontSize: 13, color: _danger),
                filled: true,
                fillColor: AppColors.colorWhite.withValues(alpha: 0.08),
                contentPadding: const EdgeInsets.all(14),
                border: border(AppColors.colorWhite.withValues(alpha: 0.4)),
                enabledBorder:
                border(AppColors.colorWhite.withValues(alpha: 0.4)),
                focusedBorder: border(AppColors.colorWhite, 2),
                errorBorder: border(_danger, 1.5),
                focusedErrorBorder: border(_danger, 2),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          style: _cancelStyle(),
          child: const Text('Отмена'),
        ),
        FilledButton(
          onPressed: _submit,
          style: _confirmStyle(),
          child: const Text('Подтвердить'),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Выбор новой даты и времени
// ─────────────────────────────────────────────────────────────────────────────

/// Возвращает (дата, время) или null, если пользователь отказался.
Future<(DateTime, TimeOfDay)?> showReschedulePickerDialog(
    BuildContext context,
    DateTime originalLocal,
    ) {
  return showDialog<(DateTime, TimeOfDay)>(
    context: context,
    builder: (_) => _PickerDialog(originalLocal: originalLocal),
  );
}

class _PickerDialog extends StatefulWidget {
  final DateTime originalLocal;
  const _PickerDialog({required this.originalLocal});

  @override
  State<_PickerDialog> createState() => _PickerDialogState();
}

class _PickerDialogState extends State<_PickerDialog> {
  late DateTime _date;
  late TimeOfDay _time;

  @override
  void initState() {
    super.initState();
    final o = widget.originalLocal;
    _date = DateTime(o.year, o.month, o.day);
    _time = TimeOfDay(hour: o.hour, minute: o.minute);
  }

  Future<void> _pickDate() async {
    final today = DateTime.now();
    final first = DateTime(today.year, today.month, today.day);
    final d = await showDatePicker(
      context: context,
      initialDate: _date.isBefore(first) ? first : _date,
      firstDate: first,
      lastDate: DateTime(2100),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: const ColorScheme.dark(
            primary: AppColors.colorCta,
            onPrimary: AppColors.colorWhite,
            surface: AppColors.colorLightBlue,
            onSurface: AppColors.colorWhite,
          ),
          dialogTheme: const DialogThemeData(
            backgroundColor: AppColors.colorLightBlue,
          ),
          textButtonTheme: TextButtonThemeData(
            style: TextButton.styleFrom(
              backgroundColor: Colors.transparent,
              foregroundColor: AppColors.colorWhite,
            ),
          ),
        ),
        child: child!,
      ),
    );
    if (d != null && mounted) setState(() => _date = d);
  }

  Future<void> _pickTime() async {
    TimeOfDay temp = _time;
    final result = await showDialog<TimeOfDay>(
      context: context,
      builder: (ctx) => _darkDialog(
        title: 'Время',
        content: SizedBox(
          height: 200,
          width: 300,
          child: CupertinoTheme(
            data: const CupertinoThemeData(
              brightness: Brightness.dark,
              textTheme: CupertinoTextThemeData(
                dateTimePickerTextStyle:
                TextStyle(fontSize: 22, color: AppColors.colorWhite),
              ),
            ),
            child: CupertinoDatePicker(
              mode: CupertinoDatePickerMode.time,
              use24hFormat: true,
              initialDateTime:
              DateTime(2025, 1, 1, _time.hour, _time.minute),
              onDateTimeChanged: (dt) =>
              temp = TimeOfDay(hour: dt.hour, minute: dt.minute),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            style: _cancelStyle(),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, temp),
            style: _confirmStyle(),
            child: const Text('ОК'),
          ),
        ],
      ),
    );
    if (result != null && mounted) setState(() => _time = result);
  }

  Widget _row({
    required IconData icon,
    required String label,
    required String value,
    required VoidCallback onTap,
  }) {
    return Material(
      color: AppColors.colorWhite.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Icon(icon, size: 22, color: AppColors.colorWhite),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label,
                        style: const TextStyle(fontSize: 12, color: _muted)),
                    const SizedBox(height: 2),
                    Text(value,
                        style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: AppColors.colorWhite)),
                  ],
                ),
              ),
              const Icon(Icons.edit_outlined, size: 18, color: _muted),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dateStr = '${_two(_date.day)}.${_two(_date.month)}.${_date.year}';
    final timeStr = '${_two(_time.hour)}:${_two(_time.minute)}';

    return _darkDialog(
      title: 'Перенести тренировку',
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _row(
              icon: Icons.calendar_today,
              label: 'Дата',
              value: dateStr,
              onTap: _pickDate,
            ),
            const SizedBox(height: 8),
            _row(
              icon: Icons.access_time,
              label: 'Время',
              value: timeStr,
              onTap: _pickTime,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          style: _cancelStyle(),
          child: const Text('Отмена'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, (_date, _time)),
          style: _confirmStyle(),
          child: const Text('Перенести'),
        ),
      ],
    );
  }
}