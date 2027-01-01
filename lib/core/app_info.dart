/// Informações públicas do Orva usadas na área "Sobre o Orva".
///
/// Mantenha [orvaVersion] igual à versão em `pubspec.yaml` e à release atual.
const String orvaVersion = '4.3.0+16';
const String orvaVersionName = '4.3.0';
const String orvaAuthorName = 'Guilherme Andraz';
const String orvaRepoUrl = 'https://github.com/guiguix7/Orva';
const String orvaWebUrl = 'https://guiguix7.github.io/Orva/';
const String orvaAuthorUrl = 'https://github.com/guiguix7';

class OrvaReleaseNote {
  const OrvaReleaseNote({
    required this.version,
    required this.date,
    required this.title,
    required this.items,
  });

  final String version;
  final String date;
  final String title;
  final List<String> items;
}

const List<OrvaReleaseNote> orvaReleaseNotes = [
  OrvaReleaseNote(
    version: '4.3.0',
    date: '01/01/2027',
    title:
        'Hábitos 2.0, metas inteligentes, comportamentos e modelos de missão',
    items: [
      'Hábitos com tipo construir/reduzir, meta semanal, pausa e histórico mensal em calendário.',
      'Metas com prioridade, etapas e progresso automático vinculado a hábitos, estudos, checklists ou missões.',
      'Área privada de Comportamentos para registrar vontades e ocorrências separadas, com análise de frequência e gatilhos.',
      'Modelos prontos de missão em Missões.',
      'Revisão semanal e lista de compras incluídas nesta versão.',
      'Backup e banco local atualizados para a versão 11, com atualização automática de backups antigos.',
    ],
  ),
  OrvaReleaseNote(
    version: '4.2.0',
    date: '31/12/2026',
    title: 'Tutorial, perfil inicial e termos',
    items: [
      'Tour guiado para novos usuários com as principais áreas do app.',
      'Questionário inicial opcional: nome, idade, peso, gênero e cor do app.',
      'Termos de Uso e Política de Privacidade com aceite obrigatório antes de usar o app.',
      'Documentos legais disponíveis depois em Mais → Sobre o Orva.',
    ],
  ),
  OrvaReleaseNote(
    version: '4.1.0',
    date: '31/12/2026',
    title: 'Agenda em destaque e rotina em vários dias',
    items: [
      'Agenda agora fica na barra inferior, ao lado de Hoje.',
      'Editor de rotina permite marcar vários dias de uma vez, com atalhos "Seg a Sex" e "Todos os dias".',
      'Carregamento com skeleton no início e nas telas principais.',
      'Correções na atualização da aba Metas, da Agenda e em checklists com dias inválidos.',
      'Nova área "Sobre o Orva" com novidades, animações, créditos e link do GitHub.',
      'Publicação automática da versão web/PWA a cada envio para a branch main.',
    ],
  ),
  OrvaReleaseNote(
    version: '4.0.1',
    date: '31/12/2026',
    title: 'Correção de abertura no Android',
    items: [
      'Corrigido o crash na abertura do APK release causado pela remoção de classes pelo R8.',
      'Web/PWA publicada em guiguix7.github.io/Orva.',
    ],
  ),
  OrvaReleaseNote(
    version: '4.0.0',
    date: '26/12/2026',
    title: 'Chama, XP, missões e mais',
    items: [
      'Chama, níveis, XP, escudos, pausas e conquistas locais.',
      'Missões manuais e integradas aos registros.',
      'Nove widgets do Android, ícones alternativos e lembretes opcionais.',
    ],
  ),
];
