import 'package:flutter/material.dart';
import 'package:formeo/core/constants/colors.dart';

/// Визуальный вес варианта в диалоге выбора действия.
enum ActionTone {
  /// Обычное основное действие (например, «Перенести»).
  primary,

  /// Необратимое/деструктивное действие с рамкой (например, «Отменить»).
  danger,

  /// Самое опасное действие, без заливки (например, «Удалить»).
  dangerSubtle,
}

class ActionDialogOption<T> {
  final T value;
  final String label;
  final IconData icon;
  final ActionTone tone;

  const ActionDialogOption({
    required this.value,
    required this.label,
    required this.icon,
    this.tone = ActionTone.primary,
  });
}

// Цвета подобраны под ТЁМНУЮ поверхность диалога (colorLightBlue = #2A4066):
// светло-красный ≈5:1, приглушённый текст ≈7:1.
const _dangerColor = Color(0xFFFCA5A5);
const _mutedText = Color(0xFFD1D5DB);

/// Диалог выбора действия: варианты идут вертикальным списком кнопок
/// во всю ширину, внизу — «Назад». Возвращает value выбранного варианта
/// или null (кнопка «Назад» / тап вне диалога).
///
/// Все стили заданы явно, потому что глобальный textButtonTheme в main.dart
/// красит TextButton в colorDarkRed, из‑за чего текст в диалогах сливался с фоном.
Future<T?> showActionDialog<T>({
  required BuildContext context,
  required String title,
  String? message,
  required List<ActionDialogOption<T>> options,
  String backLabel = 'Назад',
}) {
  return showDialog<T>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: AppColors.colorLightBlue,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
      contentPadding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      title: Text(
        title,
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: AppColors.colorWhite,
        ),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (message != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Text(
                  message,
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.4,
                    color: _mutedText,
                  ),
                ),
              ),
            for (var i = 0; i < options.length; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              _optionButton<T>(ctx, options[i]),
            ],
          ],
        ),
      ),
      actions: [
        SizedBox(
          width: double.infinity,
          child: TextButton(
            onPressed: () => Navigator.pop(ctx),
            style: TextButton.styleFrom(
              backgroundColor: Colors.transparent,
              foregroundColor: _mutedText,
              minimumSize: const Size.fromHeight(48),
              textStyle:
              const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
            child: Text(backLabel),
          ),
        ),
      ],
    ),
  );
}

Widget _optionButton<T>(BuildContext ctx, ActionDialogOption<T> o) {
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
  const textStyle = TextStyle(fontSize: 15, fontWeight: FontWeight.w600);
  void onTap() => Navigator.pop(ctx, o.value);
  final icon = Icon(o.icon, size: 20);
  final label = Text(o.label);

  switch (o.tone) {
    case ActionTone.primary:
      return FilledButton.icon(
        onPressed: onTap,
        icon: icon,
        label: label,
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.colorWhite,
          foregroundColor: AppColors.colorBlue,
          minimumSize: const Size.fromHeight(50),
          shape: shape,
          textStyle: textStyle,
        ),
      );
    case ActionTone.danger:
      return OutlinedButton.icon(
        onPressed: onTap,
        icon: icon,
        label: label,
        style: OutlinedButton.styleFrom(
          backgroundColor: Colors.transparent,
          foregroundColor: _dangerColor,
          side: const BorderSide(color: _dangerColor, width: 1.5),
          minimumSize: const Size.fromHeight(50),
          shape: shape,
          textStyle: textStyle,
        ),
      );
    case ActionTone.dangerSubtle:
      return TextButton.icon(
        onPressed: onTap,
        icon: icon,
        label: label,
        style: TextButton.styleFrom(
          backgroundColor: Colors.transparent,
          foregroundColor: _dangerColor,
          minimumSize: const Size.fromHeight(48),
          shape: shape,
          textStyle: textStyle,
        ),
      );
  }
}