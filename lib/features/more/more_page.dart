import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/theme/orva_theme.dart';
import '../about/about_page.dart';
import '../hobbies/hobbies_page.dart';
import '../habits/habits_page.dart';
import '../countdowns/countdowns_page.dart';
import '../executions/executions_page.dart';
import '../journal/journal_page.dart';
import '../notes/notes_page.dart';
import '../shopping/shopping_page.dart';
import '../review/weekly_review_page.dart';
import '../behaviors/behaviors_page.dart';
import '../calendar/calendar_page.dart';
import '../studies/study_page.dart';
import '../nutrition/nutrition_page.dart';
import '../obligations/obligations_page.dart';
import '../routine/weekly_routine_page.dart';
import '../settings/settings_page.dart';
import '../settings/developer_console_page.dart';
import '../settings/categories_page.dart';
import '../comparison/comparison_page.dart';
import '../journey/journey_page.dart';
import '../missions/missions_page.dart';
import '../profile/profile_page.dart';
import '../../core/widgets/orva_widgets.dart';

class MorePage extends StatelessWidget {
  const MorePage({super.key});

  @override
  Widget build(BuildContext context) => SafeArea(
    child: ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        Text('Mais', style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 6),
        Text(
          'Outras áreas do seu espaço pessoal.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 22),
        _ModuleTile(
          icon: Icons.local_fire_department_outlined,
          title: 'Minha jornada',
          subtitle: 'Chama, XP, níveis, conquistas e desbloqueios cosméticos.',
          tint: OrvaColors.terracotta,
          onTap: () => _open(context, const JourneyPage()),
        ),
        const SizedBox(height: 10),
        _ModuleTile(
          icon: Icons.flag_circle_outlined,
          title: 'Missões',
          subtitle: 'Metas com período, critérios e XP ao concluir.',
          tint: OrvaColors.mustard,
          onTap: () => _open(context, const MissionsPage()),
        ),
        const SizedBox(height: 10),
        _ModuleTile(
          icon: Icons.event_repeat_rounded,
          title: 'Rotina semanal',
          subtitle: 'Escreva uma vez: blocos fixos que se repetem toda semana.',
          tint: OrvaColors.primary,
          onTap: () => _open(context, const WeeklyRoutinePage()),
        ),
        const SizedBox(height: 10),
        _ModuleTile(
          icon: Icons.calendar_month_outlined,
          title: 'Calendário e tempo',
          subtitle: 'Dia, semana e mês com timeline, conflitos e tempo livre.',
          tint: OrvaColors.information,
          onTap: () => _open(context, const CalendarPage()),
        ),
        const SizedBox(height: 10),
        _ModuleTile(
          icon: Icons.repeat_rounded,
          title: 'Obrigações recorrentes',
          subtitle: 'Necessidades fixas, ocorrências, sono noturno e exceções por data.',
          tint: OrvaColors.information,
          onTap: () => _open(context, const ObligationsPage()),
        ),
        const SizedBox(height: 10),
        _ModuleTile(
          icon: Icons.school_outlined,
          title: 'Estudos',
          subtitle: 'Matérias, tópicos, sessões reais e revisões.',
          tint: OrvaColors.primary,
          onTap: () => _open(context, const StudyPage()),
        ),
        const SizedBox(height: 10),
        _ModuleTile(
          icon: Icons.restaurant_outlined,
          title: 'Alimentação e saúde',
          subtitle: 'Catálogo de alimentos, refeições planejadas e consumo registrado.',
          tint: OrvaColors.terracotta,
          onTap: () => _open(context, const NutritionPage()),
        ),
        const SizedBox(height: 10),
        _ModuleTile(
          icon: Icons.sports_esports_outlined,
          title: 'Hobbies',
          subtitle: 'Registre sessões e acompanhe metas semanais.',
          tint: OrvaColors.terracotta,
          onTap: () => _open(context, const HobbiesPage()),
        ),
        const SizedBox(height: 10),
        _ModuleTile(
          icon: Icons.track_changes_outlined,
          title: 'Hábitos',
          subtitle: 'Hábitos quantitativos com unidades personalizadas.',
          tint: OrvaColors.mustard,
          onTap: () => _open(context, const HabitsPage()),
        ),
        const SizedBox(height: 10),
        _ModuleTile(
          icon: Icons.timer_outlined,
          title: 'Execuções reais',
          subtitle: 'Cronômetro, Pomodoro e tempo realmente realizado.',
          tint: OrvaColors.terracotta,
          onTap: () => _open(context, const ExecutionsPage()),
        ),
        const SizedBox(height: 10),
        _ModuleTile(
          icon: Icons.event_outlined,
          title: 'Contagens regressivas',
          subtitle: 'Datas importantes e dias restantes.',
          tint: OrvaColors.information,
          onTap: () => _open(context, const CountdownsPage()),
        ),
        const SizedBox(height: 10),
        _ModuleTile(
          icon: Icons.edit_note_outlined,
          title: 'Notas',
          subtitle: 'Pesquise e organize ideias e aprendizados.',
          tint: const Color(0xFF7A9B76),
          onTap: () => _open(context, const NotesPage()),
        ),
        const SizedBox(height: 10),
        _ModuleTile(
          icon: Icons.psychology_outlined,
          title: 'Comportamentos',
          subtitle: 'Comportamentos que você quer reduzir, limitar ou evitar. Privado.',
          tint: OrvaColors.terracotta,
          onTap: () => _open(context, const BehaviorsPage()),
        ),
        const SizedBox(height: 10),
        _ModuleTile(
          icon: Icons.summarize_outlined,
          title: 'Revisão semanal',
          subtitle: 'Resumo da semana, comparação e reflexão guiada.',
          tint: OrvaColors.primary,
          onTap: () => _open(context, const WeeklyReviewPage()),
        ),
        const SizedBox(height: 10),
        _ModuleTile(
          icon: Icons.shopping_cart_outlined,
          title: 'Lista de compras',
          subtitle:
              'Itens para comprar, com quantidade e marcação do que já foi.',
          tint: OrvaColors.mustard,
          onTap: () => _open(context, const ShoppingPage()),
        ),
        const SizedBox(height: 10),
        _ModuleTile(
          icon: Icons.menu_book_outlined,
          title: 'Diário',
          subtitle: 'Registros privados organizados por data.',
          tint: const Color(0xFF8B6B9E),
          onTap: () => _open(context, const JournalPage()),
        ),
        const SizedBox(height: 10),
        _ModuleTile(
          icon: Icons.label_outline_rounded,
          title: 'Categorias',
          subtitle: 'Crie, renomeie e organize suas categorias personalizadas.',
          tint: OrvaColors.mustard,
          onTap: () => _open(context, const CategoriesPage()),
        ),
        const SizedBox(height: 10),
        _ModuleTile(
          icon: Icons.person_outline_rounded,
          title: 'Perfil',
          subtitle: 'Nome, data de nascimento, altura e histórico de peso.',
          tint: const Color(0xFF4A7A9E),
          onTap: () => _open(context, const ProfilePage()),
        ),
        const SizedBox(height: 10),
        _ModuleTile(
          icon: Icons.balance_outlined,
          title: 'Alter egos',
          subtitle: 'Compare Beto e Alfredo com critérios mensuráveis e período explícito.',
          tint: OrvaColors.primary,
          onTap: () => _open(context, const ComparisonPage()),
        ),
        const SizedBox(height: 10),
        _ModuleTile(
          icon: Icons.tune_rounded,
          title: 'Configurações',
          subtitle: 'Perfil local, tema e backup dos dados.',
          tint: OrvaColors.primary,
          onTap: () => _open(context, const SettingsPage()),
        ),
        const SizedBox(height: 10),
        _ModuleTile(
          icon: Icons.info_outline_rounded,
          title: 'Sobre o Orva',
          subtitle:
              'Notas de atualização, animações, créditos e link do GitHub.',
          tint: OrvaColors.information,
          onTap: () => _open(context, const AboutPage()),
        ),
        if (kDebugMode) ...[
          const SizedBox(height: 10),
          _ModuleTile(
            icon: Icons.terminal_rounded,
            title: 'Console de desenvolvimento',
            subtitle: 'Diagnósticos sanitizados desta sessão.',
            tint: OrvaColors.information,
            onTap: () => _open(context, const DeveloperConsolePage()),
          ),
        ],
        const SizedBox(height: 20),
        OrvaSurface(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.lock_outline_rounded, color: OrvaColors.primary),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Privado por padrão. As funções essenciais não dependem de uma conta nem de conexão com a internet.',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'O calendário dia/semana/mês e as missões recorrentes estão disponíveis. Gráficos históricos avançados continuam em desenvolvimento.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    ),
  );

  void _open(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }
}

class _ModuleTile extends StatelessWidget {
  const _ModuleTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.tint,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final Color tint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => OrvaSurface(
    onTap: onTap,
    child: Row(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: tint.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, color: tint, size: 24),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
        const SizedBox(width: 8),
        const Icon(Icons.chevron_right_rounded, color: OrvaColors.tertiaryText),
      ],
    ),
  );
}
