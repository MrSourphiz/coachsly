import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:get_it/get_it.dart';
import 'package:formeo/core/constants/colors.dart';
import 'package:formeo/core/constants/messenger.dart';
import 'package:formeo/domain/entities/client.dart';
import 'package:formeo/domain/entities/client_group.dart';
import 'package:formeo/domain/repositories/client_repository.dart';
import 'package:formeo/presentation/blocs/client_bloc.dart';
import 'package:formeo/presentation/blocs/retention_bloc.dart';
import 'package:formeo/presentation/blocs/schedule_bloc.dart';
import 'package:formeo/presentation/providers/user_provider.dart';
import 'package:formeo/ui/widgets/action_dialog.dart';
import 'package:formeo/ui/widgets/custom_app_bar.dart';
import 'package:formeo/ui/widgets/invitation_qr_card.dart';
import 'package:formeo/ui/widgets/universal_card.dart';

// Цвета для ТЁМНЫХ диалогов (фон colorLightBlue #2A4066)
const _dlgMuted = Color(0xFFD1D5DB);

/// Тёмный диалог в стиле приложения: глобальные AlertDialog/TextButton
/// в теме рассчитаны на светлую поверхность и дают синий на синем.
AlertDialog _darkDialog({
  required String title,
  required Widget content,
  required List<Widget> actions,
  EdgeInsetsGeometry? contentPadding,
}) {
  return AlertDialog(
    backgroundColor: AppColors.colorLightBlue,
    surfaceTintColor: Colors.transparent,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    title: Text(
      title,
      style: const TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: AppColors.colorWhite,
      ),
    ),
    contentPadding: contentPadding,
    content: content,
    actions: actions,
  );
}

ButtonStyle _dlgTextButtonStyle({bool primary = false}) => TextButton.styleFrom(
  backgroundColor: Colors.transparent,
  foregroundColor: primary ? AppColors.colorWhite : _dlgMuted,
  textStyle: TextStyle(
    fontSize: 15,
    fontWeight: primary ? FontWeight.w700 : FontWeight.w600,
  ),
);

class ClientsScreen extends StatefulWidget {
  const ClientsScreen({super.key});

  @override
  State<ClientsScreen> createState() => _ClientsScreenState();
}

class _ClientsScreenState extends State<ClientsScreen> {
  late final ClientBloc clientBloc;
  late final String trainerId;

  String _statusFilter = 'active';
  String _sessionTypeFilter = 'all';
  String _formatFilter = 'all'; // all | individual | group | online
  bool _invitationDialogShown = false;

  // ── Группы (PRO) ──
  List<ClientGroup> _groups = [];
  bool _selectionMode = false;
  final Set<String> _selectedIds = {};
  bool _merging = false;

  bool get _isPro => GetIt.instance<UserProvider>().user?.isPro ?? false;

  @override
  void initState() {
    super.initState();
    final userProvider = GetIt.instance<UserProvider>();
    final user = userProvider.user;
    if (user != null) {
      trainerId = user.id;
      clientBloc = GetIt.instance<ClientBloc>();

      // ✅ ИСПРАВЛЕНИЕ: запускаем подписку только если данных ещё нет.
      // Если пользователь вернулся на экран — используем уже живой стрим,
      // не создаём новый WebSocket.
      final currentState = clientBloc.state;
      if (currentState is! ClientLoaded) {
        clientBloc.add(SubscribeClients(trainerId));
      }
      _loadGroups();
    }
  }

  Future<void> _loadGroups() async {
    try {
      final groups =
      await GetIt.instance<ClientRepository>().fetchGroups(trainerId);
      if (mounted) setState(() => _groups = groups);
    } catch (e) {
      debugPrint('clients_screen: не удалось загрузить группы: $e');
    }
  }

  String? _groupName(String? groupId) {
    if (groupId == null) return null;
    for (final g in _groups) {
      if (g.id == groupId) return g.name;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final userProvider = GetIt.instance<UserProvider>();
    final user = userProvider.user;
    final double navBarHeight = 70.0;
    final double bottomPadding = MediaQuery.of(context).padding.bottom;

    if (user == null) {
      return Scaffold(
        body: SafeArea(
          bottom: false,
          child: Padding(
            padding: EdgeInsets.only(
                bottom: navBarHeight + bottomPadding + 70.0),
            child: Center(
              child: Text(
                'Пользователь не авторизован',
                style: Theme.of(context).textTheme.bodyLarge,
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      extendBody: true,
      appBar: CustomAppBar(
        title: 'Мои клиенты',
        trainerId: trainerId,
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _buildFilters(),
            if (_selectionMode) _buildSelectionBar(),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(
                    bottom: navBarHeight + bottomPadding + 70.0),
                child: StreamBuilder<ClientState>(
                  stream: clientBloc.stream,
                  initialData: clientBloc.state,
                  builder: (context, snapshot) {
                    final state = snapshot.data;

                    if (state is InvitationCreated) {
                      if (!_invitationDialogShown) {
                        _invitationDialogShown = true;
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          _showInvitationDialog(
                              context, _tokenFromUrl(state.invitationUrl), clientBloc);
                        });
                      }
                      return _buildClientsListOrOtherStates(
                          context, ClientLoaded(state.clients), clientBloc, trainerId);
                    }

                    return _buildClientsListOrOtherStates(
                        context, state, clientBloc, trainerId);
                  },
                ),
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: Container(
        margin: const EdgeInsets.only(bottom: 70.0),
        child: _selectionMode
            ? FloatingActionButton.extended(
          onPressed: (_selectedIds.length >= 2 && !_merging)
              ? _onMergePressed
              : null,
          backgroundColor: _selectedIds.length >= 2
              ? AppColors.colorCta
              : AppColors.colorGrey,
          foregroundColor: _selectedIds.length >= 2
              ? AppColors.colorWhite
              : AppColors.colorBlue,
          icon: _merging
              ? const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
              : const Icon(Icons.group_add),
          label: Text(_selectedIds.length >= 2
              ? 'Объединить в группу (${_selectedIds.length})'
              : 'Выберите минимум двух'),
        )
            : FloatingActionButton(
          onPressed: () => clientBloc.add(CreateInvitation(trainerId)),
          // Главное действие экрана — акцентный цвет, а не фон навигации
          backgroundColor: AppColors.colorCta,
          foregroundColor: AppColors.colorWhite,
          tooltip: 'Добавить клиента',
          child: const Icon(Icons.add),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
    );
  }

  Widget _buildFilters() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _statusChip('Активные', 'active'),
              const SizedBox(width: 8),
              _statusChip('На паузе', 'paused'),
              const Spacer(),
              _selectButton(),
            ],
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _typeChip('Все типы', 'all'),
                const SizedBox(width: 8),
                _typeChip('Разовые', 'single'),
                const SizedBox(width: 8),
                _typeChip('Абонемент', 'subscription'),
                const SizedBox(width: 8),
                _typeChip('Блок', 'block'),
              ],
            ),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _formatChip('Все форматы', 'all'),
                const SizedBox(width: 8),
                _formatChip('Индивидуально', 'individual'),
                const SizedBox(width: 8),
                _formatChip('Группы', 'group', proOnly: true),
                const SizedBox(width: 8),
                _formatChip('Онлайн', 'online'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Кнопка входа в режим выбора клиентов для объединения в группу.
  Widget _selectButton() {
    if (_selectionMode) return const SizedBox.shrink();
    return TextButton.icon(
      onPressed: () {
        if (!_isPro) {
          _showProDialog();
          return;
        }
        setState(() {
          _selectionMode = true;
          _selectedIds.clear();
        });
      },
      icon: Icon(_isPro ? Icons.checklist_rounded : Icons.lock_outline, size: 18),
      label: const Text('Выбрать'),
      style: TextButton.styleFrom(
        foregroundColor: Theme.of(context).colorScheme.surface,
        iconColor: Theme.of(context).colorScheme.surface,
        visualDensity: VisualDensity.compact,
      ),
    );
  }

  Widget _formatChip(String label, String value, {bool proOnly = false}) {
    final isSelected = _formatFilter == value;
    // Без PRO вкладку «Группы» можно открыть, только если группы уже есть
    // (после понижения тарифа — режим просмотра).
    final locked = proOnly && !_isPro && _groups.isEmpty;
    return GestureDetector(
      onTap: () {
        if (locked) {
          _showProDialog();
          return;
        }
        setState(() {
          _formatFilter = value;
          _selectedIds.clear();
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? Theme.of(context).colorScheme.secondary
              : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected
                ? Theme.of(context).colorScheme.secondary
                : Theme.of(context).colorScheme.outline.withValues(alpha: 0.4),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (locked) ...[
              Icon(Icons.lock_outline,
                  size: 12, color: Theme.of(context).colorScheme.outline),
              const SizedBox(width: 4),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                color: isSelected
                    ? Theme.of(context).colorScheme.surface
                    : Theme.of(context).colorScheme.outline,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSelectionBar() {
    return Container(
      margin: const EdgeInsets.fromLTRB(10, 0, 10, 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.secondary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(Icons.checklist_rounded,
              size: 18, color: Theme.of(context).colorScheme.secondary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Выбрано: ${_selectedIds.length}',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.surface,
              ),
            ),
          ),
          TextButton(
            onPressed: () => setState(() {
              _selectionMode = false;
              _selectedIds.clear();
            }),
            child: const Text('Отмена'),
          ),
        ],
      ),
    );
  }

  void _showProDialog() {
    showDialog(
      context: context,
      builder: (ctx) => _darkDialog(
        title: 'Группы — функция PRO',
        content: const Text(
          'Объединяйте клиентов в группы и записывайте их на групповые '
              'тренировки. Уведомления и подтверждения приходят каждому участнику. '
              'Функция доступна на тарифе PRO.',
          style: TextStyle(fontSize: 14, height: 1.4, color: _dlgMuted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            style: _dlgTextButtonStyle(primary: true),
            child: const Text('Понятно'),
          ),
        ],
      ),
    );
  }

  Future<void> _onMergePressed() async {
    final ids = _selectedIds.toList();
    final name = await _askGroupName();
    if (name == null || !mounted) return;

    setState(() => _merging = true);
    try {
      await GetIt.instance<ClientRepository>()
          .createGroup(name: name, clientIds: ids);
      if (!mounted) return;
      setState(() {
        _selectionMode = false;
        _selectedIds.clear();
        _formatFilter = 'group';
      });
      await _loadGroups();
      clientBloc.add(FetchClients(trainerId));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Группа «$name» создана · ${ids.length} клиентов')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    } finally {
      if (mounted) setState(() => _merging = false);
    }
  }

  Future<String?> _askGroupName() {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => _darkDialog(
        title: 'Новая группа',
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 60,
          textCapitalization: TextCapitalization.sentences,
          style: const TextStyle(color: AppColors.colorWhite, fontSize: 15),
          cursorColor: AppColors.colorWhite,
          decoration: InputDecoration(
            filled: false,
            hintText: 'Например: Утренняя группа',
            hintStyle: TextStyle(
                color: AppColors.colorWhite.withValues(alpha: 0.55)),
            counterStyle: const TextStyle(color: _dlgMuted),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(
                  color: AppColors.colorWhite.withValues(alpha: 0.5)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide:
              const BorderSide(color: AppColors.colorWhite, width: 2),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            style: _dlgTextButtonStyle(),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () {
              final name = controller.text.trim();
              if (name.isEmpty) return;
              Navigator.pop(ctx, name);
            },
            style: _dlgTextButtonStyle(primary: true),
            child: const Text('Создать'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteGroup(String groupId, String name) async {
    final confirmed = await showActionDialog<bool>(
      context: context,
      title: 'Расформировать «$name»?',
      message: 'Участники станут индивидуальными клиентами. '
          'Уже созданные записи в расписании сохранятся.',
      backLabel: 'Отмена',
      options: const [
        ActionDialogOption<bool>(
          value: true,
          label: 'Расформировать',
          icon: Icons.group_off_outlined,
          tone: ActionTone.danger,
        ),
      ],
    );
    if (confirmed != true) return;
    try {
      await GetIt.instance<ClientRepository>().deleteGroup(groupId);
      await _loadGroups();
      clientBloc.add(FetchClients(trainerId));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Группа «$name» расформирована')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Widget _statusChip(String label, String value) {
    final isSelected = _statusFilter == value;
    return GestureDetector(
      onTap: () => setState(() {
        _statusFilter = value;
        _selectedIds.clear();
      }),
      child: Container(
        padding:
        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? Theme.of(context).colorScheme.secondary
              : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected
                ? Theme.of(context).colorScheme.secondary
                : Theme.of(context)
                .colorScheme
                .outline
                .withValues(alpha: 0.5),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight:
            isSelected ? FontWeight.w600 : FontWeight.normal,
            color: isSelected
                ? Theme.of(context).colorScheme.surface
                : Theme.of(context).colorScheme.outline,
          ),
        ),
      ),
    );
  }

  Widget _typeChip(String label, String value) {
    final isSelected = _sessionTypeFilter == value;
    return GestureDetector(
      onTap: () => setState(() {
        _sessionTypeFilter = value;
        _selectedIds.clear();
      }),
      child: Container(
        padding:
        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? Theme.of(context).colorScheme.secondary
              : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected
                ? Theme.of(context).colorScheme.secondary
                : Theme.of(context)
                .colorScheme
                .outline
                .withValues(alpha: 0.4),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight:
            isSelected ? FontWeight.w600 : FontWeight.normal,
            color: isSelected
                ? Theme.of(context).colorScheme.surface
                : Theme.of(context).colorScheme.outline,
          ),
        ),
      ),
    );
  }

  Widget _buildClientsListOrOtherStates(
      BuildContext context,
      ClientState? state,
      ClientBloc clientBloc,
      String trainerId,
      ) {
    if (state is ClientLoading) {
      return Center(
        child: CircularProgressIndicator(
          valueColor: AlwaysStoppedAnimation<Color>(
            Theme.of(context).colorScheme.secondary,
          ),
        ),
      );
    } else if (state is ClientLoaded) {
      var clients = state.clients;

      clients =
          clients.where((c) => c.status == _statusFilter).toList();

      if (_sessionTypeFilter != 'all') {
        clients = clients
            .where((c) => c.defaultSessionType == _sessionTypeFilter)
            .toList();
      }

      if (_formatFilter != 'all') {
        clients =
            clients.where((c) => c.trainingFormat == _formatFilter).toList();
      }

      if (clients.isEmpty) {
        final isFiltered = _statusFilter != 'active' ||
            _sessionTypeFilter != 'all' ||
            _formatFilter != 'all';

        if (isFiltered) {
          return Center(
            child: Text(
              'Нет клиентов по выбранному фильтру',
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: Theme.of(context).colorScheme.outline,
              ),
              textAlign: TextAlign.center,
            ),
          );
        }

        return _buildEmptyState(context);
      }

      return _buildClientsList(context, clients, trainerId);
    } else if (state is ClientError) {
      return Center(
        child: Text(
          state.message,
          style: Theme.of(context).textTheme.bodyLarge,
        ),
      );
    }
    return Center(
      child: Text(
        'Инициализация...',
        style: Theme.of(context).textTheme.bodyLarge,
      ),
    );
  }

  /// Список клиентов с подсветкой проблемных (red/yellow) по retention-сигналам.
  ///
  /// Сигналы подгружаются, если:
  ///  • у тренера включён механизм удержания (users.retention_enabled) —
  ///    подсвечиваются все клиенты;
  ///  • механизм выключен, но в списке есть демо-клиенты — подсвечиваются
  ///    ТОЛЬКО демо-клиенты, чтобы тренер увидел, как работает функция,
  ///    и над списком показывается подсказка включить механизм.
  /// Иначе — обычный список без лишнего запроса.
  Widget _buildClientsList(
      BuildContext context,
      List<Client> clients,
      String trainerId,
      ) {
    final trainer = GetIt.instance<UserProvider>().user;
    final retentionEnabled = trainer?.retentionEnabled ?? false;
    final hasDemo = clients.any((c) => c.isDemo);

    if (!retentionEnabled && !hasDemo) {
      return _buildClientsListView(context, clients, const {});
    }

    // Демо-режим при выключенном механизме: подсвечиваем только демо-клиентов.
    final demoOnly = !retentionEnabled;
    final allowedIds = demoOnly
        ? clients.where((c) => c.isDemo).map((c) => c.id).toSet()
        : null;

    return BlocProvider(
      create: (_) => GetIt.instance<RetentionBloc>()
        ..add(LoadActiveSignalsEvent(trainerId)),
      child: BlocBuilder<RetentionBloc, RetentionState>(
        buildWhen: (prev, curr) =>
        curr is SignalsLoaded || curr is RetentionLoading || curr is RetentionError,
        builder: (context, state) {
          final signalLevelByClientId = <String, String>{};

          if (state is RetentionError) {
            // Не блокируем список из-за сбоя загрузки сигналов.
            debugPrint('RetentionBloc: не удалось загрузить сигналы удержания: ${state.message}');
          } else if (state is SignalsLoaded) {
            for (final signal in state.signals) {
              if (signal.isResolved) continue;
              if (allowedIds != null && !allowedIds.contains(signal.clientId)) continue;
              final current = signalLevelByClientId[signal.clientId];
              // Если у клиента несколько активных сигналов — красный важнее жёлтого.
              if (current == null || (current != 'red' && signal.signalLevel == 'red')) {
                signalLevelByClientId[signal.clientId] = signal.signalLevel;
              }
            }
          }

          final sortedClients =
          _sortBySignalPriority(clients, signalLevelByClientId);
          final list =
          _buildClientsListView(context, sortedClients, signalLevelByClientId);

          if (!demoOnly) return list;

          return Column(
            children: [
              _buildRetentionDemoHint(context),
              Expanded(child: list),
            ],
          );
        },
      ),
    );
  }

  /// Подсказка в демо-режиме, когда механизм удержания у тренера выключен.
  Widget _buildRetentionDemoHint(BuildContext context) {
    const amber = Color(0xFFF59E0B);
    return Container(
      margin: const EdgeInsets.fromLTRB(10, 4, 10, 6),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: amber.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: amber.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.shield_outlined, color: amber, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Так Formeo подсвечивает клиентов под риском ухода — '
                  'это пример на демо-клиентах. Чтобы следить за вашими '
                  'реальными клиентами, включите механизм удержания в настройках.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.surface,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Приоритет сигнала для сортировки: чем меньше число — тем выше в списке.
  /// red (0) → yellow (1) → без сигнала (2). Внутри группы порядок клиентов
  /// не меняется (List.sort в Dart — не гарантированно стабилен, поэтому
  /// сортируем по индексу как вторичному ключу).
  int _signalPriority(String? level) {
    switch (level) {
      case 'red':
        return 0;
      case 'yellow':
        return 1;
      default:
        return 2;
    }
  }

  List<Client> _sortBySignalPriority(
      List<Client> clients,
      Map<String, String> signalLevelByClientId,
      ) {
    final indexed = clients.asMap().entries.toList();
    indexed.sort((a, b) {
      final priorityA = _signalPriority(signalLevelByClientId[a.value.id]);
      final priorityB = _signalPriority(signalLevelByClientId[b.value.id]);
      if (priorityA != priorityB) return priorityA.compareTo(priorityB);
      // Внутри одной группы сохраняем исходный порядок (по имени/дате из бэка).
      return a.key.compareTo(b.key);
    });
    return indexed.map((e) => e.value).toList();
  }

  Widget _buildClientsListView(
      BuildContext context,
      List<Client> clients,
      Map<String, String> signalLevelByClientId,
      ) {
    // Вкладка «Группы» — клиенты по разделам с названием группы
    if (_formatFilter == 'group' && !_selectionMode) {
      return _buildGroupSections(context, clients, signalLevelByClientId);
    }

    return ListView.builder(
      padding: const EdgeInsets.all(5),
      itemCount: clients.length,
      itemBuilder: (context, index) =>
          _buildClientItem(context, clients[index], signalLevelByClientId),
    );
  }

  Widget _buildClientItem(
      BuildContext context,
      Client client,
      Map<String, String> signalLevelByClientId,
      ) {
    final card = UniversalCardV2(
      item: client,
      retentionSignalLevel: signalLevelByClientId[client.id],
      onTap: _selectionMode
          ? () => _toggleSelected(client.id)
          : () => context.pushNamed('clientDetails', extra: client),
    );

    if (!_selectionMode) {
      return GestureDetector(
        onLongPress: _isPro
            ? () => setState(() {
          _selectionMode = true;
          _selectedIds
            ..clear()
            ..add(client.id);
        })
            : null,
        child: card,
      );
    }

    final groupName = _groupName(client.groupId);
    return Row(
      children: [
        Checkbox(
          value: _selectedIds.contains(client.id),
          onChanged: (_) => _toggleSelected(client.id),
          activeColor: AppColors.colorCta,
          checkColor: AppColors.colorWhite,
          // По умолчанию рамка = onSurface (тёмно-синий) и на синем фоне не видна
          side: const BorderSide(color: _dlgMuted, width: 2),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              card,
              if (groupName != null)
                Padding(
                  padding: const EdgeInsets.only(left: 12, bottom: 4),
                  child: Text(
                    'Сейчас в группе «$groupName» — перейдёт в новую',
                    style: TextStyle(
                      fontSize: 11,
                      color: Theme.of(context).colorScheme.outline,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  void _toggleSelected(String clientId) {
    setState(() {
      if (!_selectedIds.remove(clientId)) _selectedIds.add(clientId);
    });
  }

  Widget _buildGroupSections(
      BuildContext context,
      List<Client> clients,
      Map<String, String> signalLevelByClientId,
      ) {
    // Порядок разделов — как в _groups (по названию); «без группы» — в конце
    final byGroup = <String?, List<Client>>{};
    for (final c in clients) {
      byGroup.putIfAbsent(c.groupId, () => []).add(c);
    }
    final orderedKeys = <String?>[
      ..._groups.map((g) => g.id).where(byGroup.containsKey),
      ...byGroup.keys.where((k) => k != null && !_groups.any((g) => g.id == k)),
      if (byGroup.containsKey(null)) null,
    ];

    return ListView(
      padding: const EdgeInsets.all(5),
      children: [
        for (final key in orderedKeys) ...[
          _buildGroupHeader(context, key, byGroup[key]!.length),
          for (final c in byGroup[key]!)
            _buildClientItem(context, c, signalLevelByClientId),
          const SizedBox(height: 8),
        ],
      ],
    );
  }

  Widget _buildGroupHeader(BuildContext context, String? groupId, int count) {
    final name = groupId == null
        ? 'Без группы'
        : (_groupName(groupId) ?? 'Группа');
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 0, 4),
      child: Row(
        children: [
          Icon(Icons.groups_rounded,
              size: 18, color: Theme.of(context).colorScheme.secondary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '$name · $count',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.surface,
              ),
            ),
          ),
          if (groupId != null)
            PopupMenuButton<String>(
              icon: Icon(Icons.more_vert,
                  size: 18, color: Theme.of(context).colorScheme.outline),
              onSelected: (action) {
                if (action == 'delete') _confirmDeleteGroup(groupId, name);
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'delete', child: Text('Расформировать')),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Stack(
      children: [
        Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    color: Theme.of(context)
                        .colorScheme
                        .secondary
                        .withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.people_outline,
                    size: 40,
                    color: Theme.of(context)
                        .colorScheme
                        .secondary
                        .withValues(alpha: 0.6),
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'Клиентов пока нет',
                  style: Theme.of(context)
                      .textTheme
                      .headlineSmall
                      ?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.surface,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                Text(
                  'Нажмите кнопку\u00a0+ в правом нижнем углу, чтобы создать ссылку-приглашение в Telegram или MAX и отправить её клиенту',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.outline,
                    height: 1.5,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
        Positioned(
          bottom: 16,
          right: 72,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                'Добавить клиента',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: Theme.of(context)
                      .colorScheme
                      .secondary
                      .withValues(alpha: 0.8),
                ),
              ),
              const SizedBox(height: 4),
              Icon(
                Icons.arrow_forward,
                size: 20,
                color: Theme.of(context)
                    .colorScheme
                    .secondary
                    .withValues(alpha: 0.8),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Токен приглашения из ссылки вида https://t.me/<bot>?start=<token>.
  /// ClientBloc по-прежнему отдаёт готовую Telegram-ссылку — токен из неё
  /// подходит и для MAX, ссылку под выбранный мессенджер строит InvitationQrCard.
  String _tokenFromUrl(String url) {
    final uri = Uri.tryParse(url);
    return uri?.queryParameters['start'] ?? url.split('=').last;
  }

  void _onInvitationDismissed(ClientBloc clientBloc) {
    _invitationDialogShown = false;
    final stateBeforeDismiss = clientBloc.state;
    clientBloc.add(DismissInvitation());
    // Расписание переподписываем только если были демо-клиенты —
    // их расписание нужно почистить после замены реальным клиентом.
    if (stateBeforeDismiss is InvitationCreated &&
        stateBeforeDismiss.clients.any((c) => c.isDemo)) {
      GetIt.instance<ScheduleBloc>().add(ResubscribeSchedules(trainerId));
    }
  }

  void _showInvitationDialog(
      BuildContext context,
      String token,
      ClientBloc clientBloc,
      ) {
    // Сразу копируем ссылку для последнего выбранного мессенджера
    final initialMessenger = InvitationQrCard.lastSelected;
    Clipboard.setData(ClipboardData(text: initialMessenger.inviteUrl(token)));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Ссылка для ${initialMessenger.label} скопирована в буфер обмена'),
      ),
    );

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return _darkDialog(
          title: 'Приглашение',
          contentPadding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          content: SizedBox(
            width: 320,
            child: SingleChildScrollView(
              child: InvitationQrCard(
                token: token,
                style: InvitationCardStyle.themed,
                qrSize: 190,
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                _onInvitationDismissed(clientBloc);
              },
              style: _dlgTextButtonStyle(primary: true),
              child: const Text('Закрыть'),
            ),
          ],
        );
      },
    ).then((_) {
      // Только для закрытия через тап на barrier (вне диалога).
      // Небольшая задержка чтобы не конфликтовать с кнопкой Закрыть.
      Future.microtask(() {
        if (clientBloc.state is InvitationCreated) {
          _onInvitationDismissed(clientBloc);
        }
      });
    });
  }
}