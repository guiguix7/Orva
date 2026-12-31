import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/orva_repository.dart';
import '../../core/domain/onboarding.dart';
import '../../core/domain/profile_options.dart';
import '../../core/theme/orva_theme.dart';
import '../../core/theme/orva_tokens.dart';
import '../../core/widgets/orva_widgets.dart';
import 'legal_document_page.dart';
import 'legal_documents.dart';
import 'onboarding_state.dart';

enum OnboardingFlowMode { full, termsOnly }

class _TourStep {
  const _TourStep({
    required this.icon,
    required this.where,
    required this.title,
    required this.body,
    required this.bullets,
  });

  final IconData icon;
  final String where;
  final String title;
  final String body;
  final List<String> bullets;
}

const _tourSteps = <_TourStep>[
  _TourStep(
    icon: Icons.spa_outlined,
    where: 'Comece pela aba Hoje',
    title: 'Bem-vindo ao Orva',
    body: 'Um espaço calmo para planejar o dia, registrar o que realmente acontece e acompanhar sua evolução com dados que ficam no seu dispositivo.',
    bullets: [
      'Sem conta obrigatória e sem anúncios.',
      'Funciona offline para as funções essenciais.',
      'Você pode mudar preferências e perfil depois.',
    ],
  ),
  _TourStep(
    icon: Icons.wb_sunny_outlined,
    where: 'Barra inferior → Hoje',
    title: 'Seu dia em um só lugar',
    body: 'A aba Hoje mostra o que foi planejado e o que foi executado, além do próximo bloco e das prioridades do dia.',
    bullets: [
      'Card Seu Dia com tempo planejado x executado e linha do dia.',
      'Atalhos rápidos: Bloco, Tarefa, Registro, Hábito e Agenda.',
      'Resumo de metas, hábitos, hobbies e últimos 7 dias.',
    ],
  ),
  _TourStep(
    icon: Icons.calendar_month_outlined,
    where: 'Barra inferior → Agenda',
    title: 'Agenda e rotina semanal',
    body: 'Organize blocos de tempo no calendário e repita a rotina nos dias que quiser, sem cadastrar tudo de novo.',
    bullets: [
      'Visões Dia, Semana e Mês.',
      'No bloco, escolha vários dias com “Seg a Sex” ou “Todos os dias”.',
      'Para editar a semana inteira: Mais → Rotina semanal.',
    ],
  ),
  _TourStep(
    icon: Icons.checklist_outlined,
    where: 'Barra inferior → Checklists e Metas',
    title: 'Tarefas, metas e muito mais',
    body: 'Use checklists para o dia a dia, metas para objetivos maiores e a aba Mais para os demais módulos.',
    bullets: [
      'Checklists com recorrência, modelos e histórico.',
      'Metas com progresso, prazo e categorias.',
      'Em Mais: estudos, alimentação, hobbies, hábitos, execuções, notas, diário, perfil e configurações.',
    ],
  ),
  _TourStep(
    icon: Icons.lock_outline_rounded,
    where: 'Mais → Configurações e Sobre o Orva',
    title: 'Privacidade e controle',
    body: 'Seus dados são seus. O Orva não tem backend próprio, telemetria ou analytics e não vende informações.',
    bullets: [
      'Exporte e importe backup local em JSON quando quiser.',
      'Ative bloqueio por PIN ou biometria nas configurações.',
      'O banco local não é criptografado em repouso; use a proteção do dispositivo.',
    ],
  ),
];

const _freePaletteIds = <String>{
  'esmeralda',
  'terracota',
  'ouro',
  'oceano',
  'ameixa',
};

class OnboardingFlow extends ConsumerStatefulWidget {
  const OnboardingFlow({super.key, required this.mode, this.onCompleted});

  final OnboardingFlowMode mode;
  final VoidCallback? onCompleted;

  @override
  ConsumerState<OnboardingFlow> createState() => _OnboardingFlowState();
}

class _OnboardingFlowState extends ConsumerState<OnboardingFlow> {
  final _pageController = PageController();
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _ageController = TextEditingController();
  final _weightController = TextEditingController();

  int _pageIndex = 0;
  String? _gender;
  String _accentId = OrvaAccentPalette.defaultId;
  bool _acceptedTerms = false;
  bool _busy = false;

  bool get _isFullFlow => widget.mode == OnboardingFlowMode.full;
  int get _totalPages => _isFullFlow ? _tourSteps.length + 2 : 1;
  int get _questionnairePage => _tourSteps.length;
  int get _termsPage => _totalPages - 1;
  bool get _isTourPage => _isFullFlow && _pageIndex < _tourSteps.length;
  bool get _isQuestionnairePage =>
      _isFullFlow && _pageIndex == _questionnairePage;
  bool get _isTermsPage => _pageIndex == _termsPage;

  List<OrvaAccentPalette> get _freePalettes => OrvaAccentPalette.values
      .where((palette) => _freePaletteIds.contains(palette.id))
      .toList(growable: false);

  OrvaAccentPalette get _selectedPalette => OrvaAccentPalette.byId(_accentId);

  @override
  void dispose() {
    _pageController.dispose();
    _nameController.dispose();
    _ageController.dispose();
    _weightController.dispose();
    super.dispose();
  }

  void _goToPage(int page) {
    if (page < 0 || page >= _totalPages) return;
    final duration = OrvaMotion.resolve(
      context,
      const Duration(milliseconds: 280),
    );
    if (duration == Duration.zero) {
      _pageController.jumpToPage(page);
    } else {
      _pageController.animateToPage(
        page,
        duration: duration,
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _goBack() {
    FocusScope.of(context).unfocus();
    if (_pageIndex > 0) _goToPage(_pageIndex - 1);
  }

  void _nextFromTour() {
    FocusScope.of(context).unfocus();
    _goToPage(_pageIndex + 1);
  }

  void _skipTour() {
    FocusScope.of(context).unfocus();
    _goToPage(_questionnairePage);
  }

  void _continueFromQuestionnaire() {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    _goToPage(_questionnairePage + 1);
  }

  int? _parseAge() {
    final text = _ageController.text.trim();
    if (text.isEmpty) return null;
    return int.tryParse(text);
  }

  double? _parseWeight() {
    final text = _weightController.text.trim().replaceAll(',', '.');
    if (text.isEmpty) return null;
    return double.tryParse(text);
  }

  Future<void> _openDocument(OrvaLegalDocument document) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LegalDocumentPage(document: document),
      ),
    );
  }

  Future<void> _acceptAndFinish() async {
    if (_busy || !_acceptedTerms) return;
    FocusScope.of(context).unfocus();
    final formState = _formKey.currentState;
    if (_isFullFlow && formState != null && !formState.validate()) {
      _goToPage(_questionnairePage);
      return;
    }
    setState(() => _busy = true);
    try {
      final repository = ref.read(repositoryProvider);
      if (_isFullFlow) {
        await repository.completeOnboarding(
          name: _nameController.text,
          ageYears: _parseAge(),
          weightKg: _parseWeight(),
          gender: _gender,
          accentPaletteId: _accentId,
          termsVersion: orvaTermsVersion,
        );
        OrvaColors.applyAccent(_accentId);
      } else {
        await repository.acceptTerms(termsVersion: orvaTermsVersion);
      }
      if (!mounted) return;
      ref.invalidate(onboardingGateProvider);
      ref.invalidate(accentPaletteProvider);
      ref.invalidate(userNameProvider);
      widget.onCompleted?.call();
      if (mounted) setState(() => _busy = false);
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      showOrvaError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _pageIndex == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _pageIndex > 0) _goBack();
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              _buildHeader(context),
              Expanded(
                child: PageView(
                  controller: _pageController,
                  physics: const NeverScrollableScrollPhysics(),
                  onPageChanged: (index) => setState(() => _pageIndex = index),
                  children: _buildPages(context),
                ),
              ),
              _buildBottomBar(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final title = _isTermsPage
        ? (_isFullFlow ? 'Termos e privacidade' : 'Antes de continuar')
        : _isQuestionnairePage
        ? 'Vamos te conhecer'
        : 'Conheça o Orva';
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 12, 6),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: OrvaColors.primary,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.spa_outlined,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              if (_pageIndex > 0)
                IconButton(
                  tooltip: 'Voltar',
                  onPressed: _busy ? null : _goBack,
                  icon: const Icon(Icons.arrow_back_rounded),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Passo ${_pageIndex + 1} de $_totalPages',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              if (_isTourPage)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Text(
                    'Tour guiado',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: (_pageIndex + 1) / _totalPages,
              minHeight: 5,
              color: OrvaColors.primary,
              backgroundColor: OrvaColors.subtle,
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildPages(BuildContext context) {
    if (!_isFullFlow) {
      return [_buildTermsPage(context)];
    }
    return [
      for (final step in _tourSteps) _buildTourPage(context, step),
      _buildQuestionnairePage(context),
      _buildTermsPage(context),
    ];
  }

  Widget _buildTourPage(BuildContext context, _TourStep step) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 78,
            height: 78,
            decoration: BoxDecoration(
              color: OrvaColors.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Icon(step.icon, color: OrvaColors.primary, size: 38),
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: OrvaColors.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.place_outlined, size: 15, color: OrvaColors.primary),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    step.where,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: OrvaColors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(step.title, style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 10),
          Text(
            step.body,
            style: Theme.of(context).textTheme.bodyLarge
                ?.copyWith(height: 1.45),
          ),
          const SizedBox(height: 18),
          for (final bullet in step.bullets)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Icon(
                      Icons.check_circle_outline_rounded,
                      size: 19,
                      color: OrvaColors.primary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      bullet,
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 8),
          Text(
            'Dica: você pode rever estas telas e os documentos depois em Mais → Sobre o Orva.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  Widget _buildQuestionnairePage(BuildContext context) {
    final palette = _selectedPalette;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Conte um pouco sobre você',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 8),
            Text(
              'Todos os campos são opcionais e ficam só neste dispositivo. Você pode mudar depois em Mais → Perfil e Configurações.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 18),
            TextFormField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              maxLength: 60,
              decoration: const InputDecoration(
                labelText: 'Como você quer ser chamado?',
                hintText: 'Nome ou apelido (opcional)',
                counterText: '',
                prefixIcon: Icon(Icons.person_outline_rounded),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _ageController,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.next,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(3),
              ],
              validator: (value) {
                final text = value?.trim() ?? '';
                if (text.isEmpty) return null;
                final age = int.tryParse(text);
                if (age == null || age < 1 || age > 120) {
                  return 'Informe uma idade entre 1 e 120 anos.';
                }
                return null;
              },
              decoration: const InputDecoration(
                labelText: 'Idade (opcional)',
                suffixText: 'anos',
                prefixIcon: Icon(Icons.cake_outlined),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _weightController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              textInputAction: TextInputAction.done,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9,.]')),
                LengthLimitingTextInputFormatter(6),
              ],
              validator: (value) {
                final text = value?.trim() ?? '';
                if (text.isEmpty) return null;
                final weight = double.tryParse(text.replaceAll(',', '.'));
                if (weight == null ||
                    !weight.isFinite ||
                    weight <= 0 ||
                    weight > 1000) {
                  return 'Informe um peso válido em kg.';
                }
                return null;
              },
              decoration: const InputDecoration(
                labelText: 'Peso (opcional)',
                hintText: 'Ex.: 72,5',
                suffixText: 'kg',
                prefixIcon: Icon(Icons.monitor_weight_outlined),
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _gender,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Gênero (opcional)',
                prefixIcon: Icon(Icons.diversity_1_outlined),
              ),
              items: [
                for (final option in orvaGenderOptions)
                  DropdownMenuItem(value: option, child: Text(option)),
              ],
              onChanged: _busy
                  ? null
                  : (value) => setState(() => _gender = value),
            ),
            const SizedBox(height: 22),
            Text('Cor do app', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              'Escolha uma das cinco cores gratuitas. Outras podem ser desbloqueadas com o uso do app.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final option in _freePalettes)
                  ChoiceChip(
                    label: Text(option.label),
                    avatar: CircleAvatar(
                      backgroundColor: option.primary,
                      radius: 9,
                    ),
                    selected: _accentId == option.id,
                    onSelected: _busy
                        ? null
                        : (_) => setState(() => _accentId = option.id),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [palette.primary900, palette.primary],
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.palette_outlined,
                      color: Colors.white,
                      size: 21,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Prévia · ${palette.label}',
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(color: Colors.white),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Botões, Agenda e gráficos usam esta cor.',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: Colors.white.withValues(alpha: 0.8),
                              ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTermsPage(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!_isFullFlow) ...[
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: OrvaColors.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Icon(
                Icons.lock_outline_rounded,
                color: OrvaColors.primary,
                size: 34,
              ),
            ),
            const SizedBox(height: 16),
          ],
          Text(
            _isFullFlow
                ? 'Antes de começar, leia e aceite'
                : 'Seus dados já estão neste dispositivo',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 10),
          Text(
            'Para usar o Orva, leia os Termos de Uso e a Política de Privacidade e marque a caixa de aceite. O aceite fica registrado localmente neste dispositivo.',
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(height: 1.45),
          ),
          const SizedBox(height: 18),
          _LegalTile(
            icon: Icons.gavel_outlined,
            title: orvaTermsDocument.title,
            subtitle: 'Regras de uso, responsabilidades e limitações.',
            onTap: () => _openDocument(orvaTermsDocument),
          ),
          const SizedBox(height: 10),
          _LegalTile(
            icon: Icons.privacy_tip_outlined,
            title: orvaPrivacyPolicy.title,
            subtitle: 'Quais dados ficam no aparelho, backups e integrações opcionais.',
            onTap: () => _openDocument(orvaPrivacyPolicy),
          ),
          const SizedBox(height: 16),
          OrvaSurface(
            padding: EdgeInsets.zero,
            child: Material(
              type: MaterialType.transparency,
              child: CheckboxListTile(
                value: _acceptedTerms,
                onChanged: _busy
                    ? null
                    : (value) =>
                          setState(() => _acceptedTerms = value ?? false),
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 4,
                ),
                title: const Text(
                  'Li e aceito os Termos de Uso e a Política de Privacidade.',
                ),
                subtitle: Text(
                  'Versão $orvaTermsVersion · atualizada em $orvaTermsUpdatedAt',
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Resumo rápido: o Orva é uma ferramenta local de organização pessoal, não um serviço médico, psicológico, financeiro ou jurídico. Seus dados ficam no dispositivo, sem conta obrigatória, anúncios ou telemetria. Você controla backups, bloqueio e integrações opcionais.',
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(height: 1.45),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomBar(BuildContext context) {
    Widget? primaryAction;
    Widget? secondaryAction;
    if (_isTourPage) {
      secondaryAction = TextButton(
        onPressed: _busy ? null : _skipTour,
        child: const Text('Pular tour'),
      );
      primaryAction = FilledButton(
        onPressed: _busy ? null : _nextFromTour,
        child: Text(
          _pageIndex == _tourSteps.length - 1 ? 'Continuar' : 'Próximo',
        ),
      );
    } else if (_isQuestionnairePage) {
      secondaryAction = TextButton(
        onPressed: _busy ? null : _goBack,
        child: const Text('Voltar'),
      );
      primaryAction = FilledButton(
        onPressed: _busy ? null : _continueFromQuestionnaire,
        child: const Text('Continuar'),
      );
    } else {
      final canAccept = _acceptedTerms && !_busy;
      final button = FilledButton(
        onPressed: canAccept ? _acceptAndFinish : null,
        child: _busy
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Text('Aceitar e começar'),
      );
      if (!_isFullFlow) {
        primaryAction = SizedBox(width: double.infinity, child: button);
      } else {
        secondaryAction = TextButton(
          onPressed: _busy ? null : _goBack,
          child: const Text('Voltar'),
        );
        primaryAction = button;
      }
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (secondaryAction == null) {
            return SizedBox(width: double.infinity, child: primaryAction!);
          }
          if (constraints.maxWidth < 360) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                primaryAction!,
                const SizedBox(height: 4),
                secondaryAction,
              ],
            );
          }
          return Row(
            children: [secondaryAction, const Spacer(), primaryAction!],
          );
        },
      ),
    );
  }
}

class _LegalTile extends StatelessWidget {
  const _LegalTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return OrvaSurface(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: OrvaColors.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: OrvaColors.primary, size: 21),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
          const SizedBox(width: 6),
          const Icon(
            Icons.chevron_right_rounded,
            color: OrvaColors.tertiaryText,
          ),
        ],
      ),
    );
  }
}
