import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:formeo/core/constants/colors.dart';
import 'package:formeo/core/service/onboarding_progress_service.dart';
import 'package:formeo/core/constants/billing_config.dart';

// ─────────────────────────────────────────────────────────────
//  OnboardingInfoScreen — Блок 1 (4 информационных слайда)
//
//  Слайд 0 — Уведомления о тренировках
//  Слайд 1 — Блоки и абонементы
//  Слайд 2 — Оплаты
//  Слайд 3 — Удержание клиентов
//
//  После последнего слайда → /onboarding (настройка профиля)
// ─────────────────────────────────────────────────────────────

class OnboardingInfoScreen extends StatefulWidget {
  const OnboardingInfoScreen({super.key});

  @override
  State<OnboardingInfoScreen> createState() => _OnboardingInfoScreenState();
}

class _OnboardingInfoScreenState extends State<OnboardingInfoScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;
  static const int _totalPages = 5;
  // Шаги 0–3 в глобальном прогресс-баре
  static const int _globalStepOffset = 0;

  void _nextPage() {
    if (_currentPage < _totalPages - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    } else {
      context.go('/onboarding');
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.colorBlue,
      body: SafeArea(
        child: Column(
          children: [
            // ── Глобальный прогресс-бар ──
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: OnboardingProgressBar(),
            ),

            // ── Контент ──
            Expanded(
              child: PageView(
                controller: _pageController,
                physics: const NeverScrollableScrollPhysics(),
                onPageChanged: (i) {
                  setState(() => _currentPage = i);
                  GetIt.instance<OnboardingProgressService>()
                      .setStep(_globalStepOffset + i);
                },
                children: [
                  _buildSlide0Notifications(),
                  _buildSlide1Blocks(),
                  _buildSlide2Payments(),
                  _buildSlide3Retention(),
                  _buildSlide4Fatsecret(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── Общие виджеты ───

  Widget _proBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.colorCta.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
            color: AppColors.colorCta.withValues(alpha: 0.4)),
      ),
      child: const Text(
        'PRO',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: Color(0xFFFCA5A5),
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _buildSlideShell({
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    required String title,
    required String subtitle,
    required String buttonLabel,
    required List<Widget> content,
    bool proBadge = false,
  }) {
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Иконка + бейдж Pro
                Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: iconBg,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(icon, color: iconColor, size: 26),
                    ),
                    if (proBadge && BillingConfig.inAppPaymentsAllowed) ...[
                      const SizedBox(width: 10),
                      _proBadge(),
                    ],
                  ],
                ),
                const SizedBox(height: 16),

                // Заголовок
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: AppColors.colorWhite,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 8),

                // Подзаголовок (1–2 строки)
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 15,
                    color: AppColors.colorWhite.withValues(alpha: 0.8),
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 20),

                // Контент слайда
                ...content,
              ],
            ),
          ),
        ),

        // Кнопка закреплена: всегда на виду, не уезжает под длинный контент
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
          child: SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _nextPage,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.colorCta,
                foregroundColor: AppColors.colorWhite,
                minimumSize: const Size.fromHeight(56),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(
                buttonLabel,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Компактная карточка: иконка + заголовок + (необязательно) описание.
  Widget _infoRow({
    required IconData icon,
    required Color color,
    required String title,
    String? description,
  }) {
    return _infoCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.colorWhite,
                    height: 1.3,
                  ),
                ),
                if (description != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    description,
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.colorWhite.withValues(alpha: 0.7),
                      height: 1.4,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoCard({required Widget child, Color? borderColor}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.colorWhite.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: borderColor ?? AppColors.colorWhite.withValues(alpha: 0.1),
        ),
      ),
      child: child,
    );
  }

  Widget _sectionLabel(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      text.toUpperCase(),
      style: TextStyle(
        fontSize: 12,
        color: AppColors.colorWhite.withValues(alpha: 0.6),
        letterSpacing: 0.8,
        fontWeight: FontWeight.w500,
      ),
    ),
  );

  // ─── Слайд 0: Уведомления ───

  Widget _buildSlide0Notifications() {
    return _buildSlideShell(
      icon: Icons.notifications_active_outlined,
      iconColor: const Color(0xFF60A5FA),
      iconBg: const Color(0xFF60A5FA).withValues(alpha: 0.15),
      title: 'Хватит быть будильником для клиентов',
      subtitle: 'Добавь тренировку в календарь, остальное сделает бот Formeo.',
      buttonLabel: 'Далее',
      content: [
        _buildTimelineItem(
          timeLabel: 'Сейчас',
          dotColor: const Color(0xFF60A5FA),
          showLine: true,
          title: 'Тренировка добавлена',
          description: 'Клиент получает сообщение в Telegram с датой и временем',
          tags: null,
        ),
        _buildTimelineItem(
          timeLabel: 'За 24ч',
          dotColor: const Color(0xFF60A5FA),
          showLine: true,
          title: 'Бот спрашивает придёт или нет',
          description: 'Клиент отвечает кнопкой прямо в чате',
          tags: ['✓ Приду', '✗ Отменяю'],
        ),
        _buildTimelineItem(
          timeLabel: 'За 8ч',
          dotColor: const Color(0xFFF59E0B),
          showLine: true,
          title: 'Бот напомнит снова если клиент не ответил',
          description: null,
          accentColor: const Color(0xFFF59E0B),
        ),
        _buildTimelineItem(
          timeLabel: '!',
          dotColor: const Color(0xFFF87171),
          showLine: false,
          title: 'В случае форс-мажора Formeo предупредит тебя',
          description: null,
          accentColor: const Color(0xFFF87171),
          titleColor: const Color(0xFFF87171),
        ),
      ],
    );
  }

  Widget _buildTimelineItem({
    required String timeLabel,
    required Color dotColor,
    required bool showLine,
    required String title,
    String? description,
    List<String>? tags,
    Color? accentColor,
    Color? titleColor,
  }) {
    final cardBg = accentColor != null
        ? accentColor.withValues(alpha: 0.1)
        : AppColors.colorWhite.withValues(alpha: 0.07);
    final cardBorder = accentColor != null
        ? accentColor.withValues(alpha: 0.25)
        : AppColors.colorWhite.withValues(alpha: 0.1);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Время
        SizedBox(
          width: 48,
          child: Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Text(
              timeLabel,
              style: TextStyle(
                fontSize: 12,
                color: titleColor ?? AppColors.colorWhite.withValues(alpha: 0.65),
              ),
            ),
          ),
        ),
        // Точка + линия
        SizedBox(
          width: 14,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                ),
              ),
              if (showLine)
                Container(
                  width: 1.5,
                  height: 52,
                  color: AppColors.colorWhite.withValues(alpha: 0.15),
                  margin: const EdgeInsets.symmetric(vertical: 3),
                ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        // Карточка
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: cardBorder),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: titleColor ?? AppColors.colorWhite,
                    ),
                  ),
                  if (description != null) ...[
                    const SizedBox(height: 3),
                    Text(
                      description,
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.colorWhite.withValues(alpha: 0.7),
                        height: 1.4,
                      ),
                    ),
                  ],
                  if (tags != null) ...[
                    const SizedBox(height: 7),
                    Row(
                      children: tags.map((tag) {
                        final isPositive = tag.startsWith('✓');
                        return Container(
                          margin: const EdgeInsets.only(right: 6),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: isPositive
                                ? const Color(0xFF34D399).withValues(alpha: 0.15)
                                : const Color(0xFFF87171).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            tag,
                            style: TextStyle(
                              fontSize: 12,
                              color: isPositive
                                  ? const Color(0xFF34D399)
                                  : const Color(0xFFF87171),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ─── Слайд 1: Блоки и абонементы ───

  Widget _buildSlide1Blocks() {
    return _buildSlideShell(
      icon: Icons.inventory_2_outlined,
      iconColor: const Color(0xFFA78BFA),
      iconBg: const Color(0xFFA78BFA).withValues(alpha: 0.15),
      title: 'Считать блоки в уме? Забудь.',
      subtitle: 'Formeo сам списывает тренировки и показывает остаток.',
      buttonLabel: 'Далее',
      content: [
        _buildBlockCard(
          name: 'Алексей Петров',
          type: 'Блок · 10 тренировок',
          badgeText: '8 из 10',
          badgeColor: const Color(0xFF34D399),
          progress: 0.8,
          progressColor: const Color(0xFF34D399),
          metaLeft: 'использовано 8',
          metaRight: 'осталось 2',
        ),
        _buildBlockCard(
          name: 'Марина Соколова',
          type: 'Абонемент · 30 дней',
          badgeText: '5 дней',
          badgeColor: const Color(0xFFF59E0B),
          progress: 0.83,
          progressColor: const Color(0xFFF59E0B),
          metaLeft: '25 из 30 дней',
          metaRight: 'истекает 14 июня',
        ),
        const SizedBox(height: 4),
        _infoRow(
          icon: Icons.bolt_outlined,
          color: const Color(0xFFA78BFA),
          title:
          'Блок заканчивается — бот сам предложит клиенту продление и пришлёт реквизиты',
        ),
      ],
    );
  }

  Widget _buildBlockCard({
    required String name,
    required String type,
    required String badgeText,
    required Color badgeColor,
    required double progress,
    required Color progressColor,
    required String metaLeft,
    required String metaRight,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.colorWhite.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
            color: AppColors.colorWhite.withValues(alpha: 0.1)),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.colorWhite,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    type,
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.colorWhite.withValues(alpha: 0.65),
                    ),
                  ),
                ],
              ),
              Container(
                padding:
                const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  badgeText,
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: badgeColor),
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress,
              backgroundColor:
              AppColors.colorWhite.withValues(alpha: 0.12),
              valueColor: AlwaysStoppedAnimation<Color>(progressColor),
              minHeight: 6,
            ),
          ),
          const SizedBox(height: 5),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(metaLeft,
                  style: TextStyle(
                      fontSize: 12,
                      color: AppColors.colorWhite.withValues(alpha: 0.65))),
              Text(metaRight,
                  style: TextStyle(
                      fontSize: 12,
                      color: AppColors.colorWhite.withValues(alpha: 0.65))),
            ],
          ),
        ],
      ),
    );
  }

  // ─── Слайд 2: Оплаты ───

  Widget _buildSlide2Payments() {
    return _buildSlideShell(
      icon: Icons.payments_outlined,
      iconColor: const Color(0xFF34D399),
      iconBg: const Color(0xFF34D399).withValues(alpha: 0.15),
      title: 'Не хочешь терять деньги — перестань напоминать об оплате вручную.',
      subtitle:
      'Клиент подтвердил тренировку — бот сразу присылает реквизиты. Не заплатил — ты видишь статус.',
      buttonLabel: 'Далее',
      content: [
        _sectionLabel('Статус по каждой тренировке'),
        _buildPaymentRow('Алексей Петров', 'Разовая · 3 июня', true),
        _buildPaymentRow('Марина Соколова', 'Разовая · 3 июня', false),
        _buildPaymentRow('Дмитрий Ларин', 'Блок 10 занятий', true),
        const SizedBox(height: 4),
        _infoRow(
          icon: Icons.receipt_long_outlined,
          color: const Color(0xFF34D399),
          title: 'Все чеки — прямо в приложении',
        ),
      ],
    );
  }

  Widget _buildPaymentRow(String name, String subtitle, bool isPaid) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.colorWhite.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
            color: AppColors.colorWhite.withValues(alpha: 0.1)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.colorWhite,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.colorWhite.withValues(alpha: 0.65),
                ),
              ),
            ],
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
            decoration: BoxDecoration(
              color: isPaid
                  ? const Color(0xFF34D399).withValues(alpha: 0.15)
                  : const Color(0xFFF87171).withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              isPaid ? 'Оплачено' : 'Не оплачено',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: isPaid
                    ? const Color(0xFF34D399)
                    : const Color(0xFFF87171),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ─── Слайд 3: Удержание ───

  Widget _buildSlide3Retention() {
    return _buildSlideShell(
      icon: Icons.monitor_heart_outlined,
      iconColor: const Color(0xFFF87171),
      iconBg: const Color(0xFFF87171).withValues(alpha: 0.15),
      proBadge: true,
      title: 'Клиенты не предупреждают, что уходят, а просто молча пропадают.',
      subtitle: 'Formeo подскажет, кому написать, пока клиент не пропал совсем.',
      buttonLabel: 'Далее',
      content: [
        _sectionLabel('Сигналы в профиле каждого клиента'),
        _buildSignalRow(
          color: const Color(0xFFEF4444),
          bg: const Color(0xFFEF4444).withValues(alpha: 0.1),
          border: const Color(0xFFEF4444).withValues(alpha: 0.2),
          title: 'Красный — надо написать прямо сейчас',
          description: 'Пропустил две тренировки подряд или плохо себя чувствует',
        ),
        _buildSignalRow(
          color: const Color(0xFFF59E0B),
          bg: const Color(0xFFF59E0B).withValues(alpha: 0.08),
          border: const Color(0xFFF59E0B).withValues(alpha: 0.2),
          title: 'Жёлтый — стоит уточнить, как дела',
        ),
        _buildSignalRow(
          color: const Color(0xFF22C55E),
          bg: const Color(0xFF22C55E).withValues(alpha: 0.08),
          border: const Color(0xFF22C55E).withValues(alpha: 0.15),
          title: 'Зелёный — всё хорошо',
        ),
        const SizedBox(height: 4),
        _infoRow(
          icon: Icons.chat_bubble_outline,
          color: const Color(0xFFA78BFA),
          title:
          'Бот сам спрашивает клиентов, как дела, и раз в месяц присылает им статистику',
          description: 'Ответы ты увидишь в профиле клиента',
        ),
      ],
    );
  }

  Widget _buildSignalRow({
    required Color color,
    required Color bg,
    required Color border,
    required String title,
    String? description,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 10,
            height: 10,
            margin: const EdgeInsets.only(top: 3),
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.colorWhite,
                  ),
                ),
                if (description != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    description,
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.colorWhite.withValues(alpha: 0.7),
                      height: 1.4,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ─── Слайд 5: FatSecret (Pro) ───

  Widget _buildSlide4Fatsecret() {
    return _buildSlideShell(
      icon: Icons.restaurant_menu_outlined,
      iconColor: const Color(0xFFFBBF24),
      iconBg: const Color(0xFFFBBF24).withValues(alpha: 0.15),
      proBadge: true,
      title: 'Хватит спрашивать "что ты ел?". Просто открой профиль.',
      subtitle:
      'Клиент привязал FatSecret — ты видишь его КБЖУ за день и за неделю. Только факты.',
      buttonLabel: 'Далее',
      content: [
        _infoCard(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.link_outlined,
                  color: Color(0xFFFBBF24), size: 18),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Клиент привязывает свой аккаунт FatSecret',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.colorWhite,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Это занимает пару минут и дальше всё работает само',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.colorWhite.withValues(alpha: 0.7),
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        _infoCard(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.bar_chart_outlined,
                  color: Color(0xFF60A5FA), size: 18),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'КБЖУ клиента — у тебя в приложении',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.colorWhite,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Видишь раскладку по дням, со средним значением за неделю прямо в профиле клиента, без лишних скриншотов и пересылок',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.colorWhite.withValues(alpha: 0.7),
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}