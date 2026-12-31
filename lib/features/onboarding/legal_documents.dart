import '../../core/domain/onboarding.dart';

class OrvaLegalSection {
  const OrvaLegalSection({required this.heading, required this.paragraphs});

  final String heading;
  final List<String> paragraphs;
}

class OrvaLegalDocument {
  const OrvaLegalDocument({
    required this.title,
    required this.version,
    required this.updatedAt,
    required this.sections,
  });

  final String title;
  final String version;
  final String updatedAt;
  final List<OrvaLegalSection> sections;
}

const OrvaLegalDocument orvaTermsDocument = OrvaLegalDocument(
  title: 'Termos de Uso',
  version: orvaTermsVersion,
  updatedAt: orvaTermsUpdatedAt,
  sections: [
    OrvaLegalSection(
      heading: '1. Aceitação',
      paragraphs: [
        'Ao marcar a caixa de aceite e usar o Orva, você declara que leu e concorda com estes Termos de Uso e com a Política de Privacidade. Se não concordar, não use o aplicativo.',
      ],
    ),
    OrvaLegalSection(
      heading: '2. O que é o Orva',
      paragraphs: [
        'O Orva é uma ferramenta local de organização pessoal para planejar rotina, registrar atividades, acompanhar metas, hábitos, estudos, alimentação, notas, diário e comparações pessoais. O aplicativo não é um serviço médico, psicológico, nutricional, financeiro ou jurídico e não substitui orientação profissional.',
        'O Orva não garante resultados, produtividade ou mudança de comportamento. As informações exibidas dependem dos dados que você registra ou importa.',
      ],
    ),
    OrvaLegalSection(
      heading: '3. Uso pessoal e licença',
      paragraphs: [
        'Você pode usar o Orva para fins pessoais e não comerciais. O código-fonte está disponível no GitHub para consulta, mas não há licença open-source publicada; não redistribua, revenda ou publique versões modificadas sem autorização do autor.',
      ],
    ),
    OrvaLegalSection(
      heading: '4. Suas responsabilidades',
      paragraphs: [
        'Você é responsável pelos dados que insere e por manter cópias de segurança (backup). Use o app de forma lícita e respeitosa, sem tentar explorar falhas, contornar proteções ou prejudicar outras pessoas.',
        'O Orva não é direcionado a crianças. Se você for menor de idade, use com orientação de um responsável.',
      ],
    ),
    OrvaLegalSection(
      heading: '5. Dados, backup e disponibilidade',
      paragraphs: [
        'Os dados ficam armazenados localmente no dispositivo ou no navegador. Exportações de backup só acontecem quando você escolhe exportar. Arquivos de backup podem conter dados pessoais e devem ser guardados com cuidado.',
        'Perda de dados por desinstalação, limpeza do navegador, dano no aparelho ou falta de backup é responsabilidade do usuário. Recursos opcionais que dependem de terceiros, como Google Agenda e Firebase, podem ficar indisponíveis por motivos fora do controle do autor.',
      ],
    ),
    OrvaLegalSection(
      heading: '6. Atualizações e mudanças',
      paragraphs: [
        'O Orva pode receber atualizações, correções e novos recursos. Estes termos podem ser atualizados para refletir mudanças no app ou na legislação. Quando houver mudança material, uma nova versão do aceite pode ser solicitada antes de continuar usando o aplicativo.',
      ],
    ),
    OrvaLegalSection(
      heading: '7. Limitação de responsabilidade',
      paragraphs: [
        'O aplicativo é fornecido “como está”, sem garantia de disponibilidade contínua, ausência de erros ou adequação a um propósito específico. Na medida permitida pela lei, o autor não se responsabiliza por decisões tomadas com base nas informações exibidas ou por perdas decorrentes de dados não salvos em backup. Nada nestes termos exclui direitos legais irrenunciáveis do consumidor.',
      ],
    ),
    OrvaLegalSection(
      heading: '8. Contato',
      paragraphs: [
        'Dúvidas, sugestões ou solicitações podem ser enviadas pelo repositório do projeto: https://github.com/guiguix7/Orva.',
      ],
    ),
  ],
);

const OrvaLegalDocument orvaPrivacyPolicy = OrvaLegalDocument(
  title: 'Política de Privacidade',
  version: orvaTermsVersion,
  updatedAt: orvaTermsUpdatedAt,
  sections: [
    OrvaLegalSection(
      heading: '1. Resumo',
      paragraphs: [
        'O Orva é privado por padrão e local-first. Não há conta obrigatória, backend próprio, anúncios, telemetria ou analytics. Os dados que você registra ficam no seu dispositivo, salvo quando você decide exportar ou compartilhar.',
      ],
    ),
    OrvaLegalSection(
      heading: '2. Dados que podem ficar salvos localmente',
      paragraphs: [
        'Perfil e questionário inicial: nome ou apelido, idade, data de nascimento (se informada), altura, peso e gênero. Registros do app: rotina, blocos, obrigações, checklists, metas, hábitos, estudos, alimentação, hobbies, execuções, notas, diário, contagens regressivas, comparações, progresso (Chama/XP) e preferências como tema e cor.',
        'Esses dados são usados apenas para executar as funções do aplicativo no seu dispositivo. Eles não são vendidos, não alimentam anúncios e não são usados para perfilamento.',
      ],
    ),
    OrvaLegalSection(
      heading: '3. Onde os dados ficam',
      paragraphs: [
        'No Android, iOS, macOS, Linux e Windows, os dados ficam em um banco SQLite local do aplicativo. Na web/PWA, ficam no armazenamento local do navegador (SQLite compilado para WebAssembly sobre IndexedDB).',
        'O banco de dados não é criptografado em repouso. O bloqueio por PIN ou biometria protege o acesso ao aplicativo, mas não é criptografia do arquivo do banco. Use a proteção do dispositivo e guarde backups com cuidado.',
      ],
    ),
    OrvaLegalSection(
      heading: '4. Dados sensíveis',
      paragraphs: [
        'Registros de peso, saúde, diário, notas e hábitos são tratados como dados sensíveis. Eles permanecem locais e não são gravados em logs, widgets do Android, notificações ou snapshots externos. Os widgets exibem apenas resumos sanitizados; com o bloqueio ativado, o conteúdo é restrito.',
      ],
    ),
    OrvaLegalSection(
      heading: '5. Compartilhamento e backup',
      paragraphs: [
        'O Orva não envia seus dados para servidores próprios. Um backup só é criado quando você escolhe exportar, e o arquivo pode conter dados pessoais. Ao compartilhar um backup, você decide o destino; armazene-o em local seguro.',
      ],
    ),
    OrvaLegalSection(
      heading: '6. Serviços opcionais de terceiros',
      paragraphs: [
        'Firebase pode ser inicializado de forma opcional e não bloqueia o uso offline. O Google Agenda é desativado por padrão e só é conectado após sua ação explícita e consentimento do Google. Quando conectado, o Orva lê eventos do calendário visível e cria eventos apenas quando você confirma; o token de acesso fica em memória e os eventos não são copiados para o banco local, backup ou widgets. A Política de Privacidade do Google se aplica aos dados armazenados no Google.',
      ],
    ),
    OrvaLegalSection(
      heading: '7. Permissões',
      paragraphs: [
        'Notificações são opcionais e usadas apenas para lembretes escolhidos por você, sem conteúdo sensível. Biometria é opcional e processada pelo sistema operacional. A permissão de internet é usada apenas por integrações opcionais.',
      ],
    ),
    OrvaLegalSection(
      heading: '8. Seus direitos (LGPD)',
      paragraphs: [
        'Como os dados ficam no seu dispositivo, você pode consultar, corrigir, exportar ou excluir suas informações diretamente no app, nas telas de perfil, configurações, backup ou simplesmente desinstalando o aplicativo. Na web, limpar os dados do navegador remove o banco local. O Orva não mantém cópias próprias para atender pedidos de exclusão.',
      ],
    ),
    OrvaLegalSection(
      heading: '9. Alterações e contato',
      paragraphs: [
        'Esta política pode ser atualizada quando o app mudar. Mudanças materiais geram nova versão e podem solicitar novo aceite. Para dúvidas sobre privacidade, abra uma issue em https://github.com/guiguix7/Orva.',
      ],
    ),
  ],
);
