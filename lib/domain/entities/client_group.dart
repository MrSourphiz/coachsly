import 'package:equatable/equatable.dart';

/// Группа клиентов тренера (функция тарифа PRO).
/// Состав группы хранится в telegram_clients.group_id.
class ClientGroup extends Equatable {
  final String id;
  final String trainerId;
  final String name;
  final DateTime createdAt;

  const ClientGroup({
    required this.id,
    required this.trainerId,
    required this.name,
    required this.createdAt,
  });

  factory ClientGroup.fromJson(Map<String, dynamic> json) => ClientGroup(
    id: json['id'] as String,
    trainerId: json['trainer_id'] as String,
    name: json['name'] as String,
    createdAt: DateTime.parse(json['created_at'] as String),
  );

  @override
  List<Object?> get props => [id, trainerId, name, createdAt];
}

/// Подписи форматов занятий для UI.
const Map<String, String> kTrainingFormatLabels = {
  'individual': 'Индивидуально',
  'group': 'Группа',
  'online': 'Онлайн',
};
