import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_info.dart';
import '../../core/domain/app_update.dart';
import '../../core/platform/app_updater.dart';
import '../../core/theme/orva_theme.dart';
import '../../core/theme/orva_tokens.dart';
import '../../core/widgets/orva_widgets.dart';
import '../onboarding/legal_document_page.dart';
import '../onboarding/legal_documents.dart';

typedef OrvaLinkOpener = Future<bool> Function(Uri uri);
typedef OrvaUpdateChecker = Future<AppUpdateCheckResult> Function();
typedef OrvaUpdateInstaller = Future<void> Function(
  AppUpdateInfo info,
  void Function(double? progress) onProgress,
);

/// "Sobre o Orva": versão atual, notas de atualização, créditos e links.
/// As animações de entrada respeitam a preferência "Reduzir movimento".
class AboutPage extends StatefulWidget {
  const AboutPage({
    super.key,
    this.linkOpener,
    this.updateChecker,
    this.updateInstaller,
  });

  /// Injeta a abertura de links em testes; em produção usa `url_launcher`.
  final OrvaLinkOpener? linkOpener;

  /// Injeta a verificação e a instalação de atualizações em testes.
  final OrvaUpdateChecker? updateChecker;
  final OrvaUpdateInstaller? updateInstaller;

  @override
  State<AboutPage> createState() => _AboutPageState();
}

class _AboutPageState extends State<AboutPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entrance;
  bool _animationStarted = false;
  bool _checkingUpdate = false;
  bool _installingUpdate = false;
  AppUpdateCheckResult? _updateResult;
  double? _downloadProgress;
  String? _installMessage;
  final _updater = AppUpdater();

  @override
  void initState() {
    super.initState();
    _entrance = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_animationStarted) return;
    _animationStarted = true;
    _entrance.duration = OrvaMotion.resolve(
      context,
      const Duration(milliseconds: 700),
    );
    _entrance.forward();
  }

  @override
  void dispose() {
    _entrance.dispose();
    super.dispose();
  }

  Future<bool> _launchExternal(Uri uri) =>
      launchUrl(uri, mode: LaunchMode.externalApplication);

  Future<void> _openLink(String url) async {
    final uri = Uri.parse(url);
    var opened = false;
    try {
      opened = await (widget.linkOpener ?? _launchExternal)(uri);
    } catch (_) {
      opened = false;
    }
    if (!mounted || opened) return;
    try {
      await Clipboard.setData(ClipboardData(text: url));
    } catch (_) {
      // Clipboard can be unavailable on some restricted platforms.
    }
    if (!mounted) return;
    showOrvaMessage(
      context,
      'Não foi possível abrir o link. Link copiado para a área de transferência.',
    );
  }

  Future<void> _openLegalDocument(OrvaLegalDocument document) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LegalDocumentPage(document: document),
      ),
    );
  }

  Future<void> _checkUpdates() async {
    if (_checkingUpdate || _installingUpdate) return;
    setState(() {
      _checkingUpdate = true;
      _updateResult = null;
      _installMessage = null;
      _downloadProgress = null;
    });
    final result = await (widget.updateChecker ?? _updater.checkForUpdate)();
    if (!mounted) return;
    setState(() {
      _checkingUpdate = false;
      _updateResult = result;
    });
  }

  Future<void> _installUpdate(AppUpdateInfo info) async {
    if (_installingUpdate) return;
    setState(() {
      _installingUpdate = true;
      _downloadProgress = null;
      _installMessage = null;
    });
    final installer = widget.updateInstaller ?? _updater.downloadAndInstall;
    try {
      await installer(info, (progress) {
        if (mounted) setState(() => _downloadProgress = progress);
      });
      if (mounted) {
        setState(() {
          _installMessage =
              'Download concluído. Confirme a instalação na tela do Android.';
        });
      }
    } on AppUpdateException catch (error) {
      if (mounted) setState(() => _installMessage = error.message);
    } catch (_) {
      if (mounted) {
        setState(() {
          _installMessage =
              'Não foi possível concluir a atualização. Tente novamente.';
        });
      }
    } finally {
      if (mounted) setState(() => _installingUpdate = false);
    }
  }

  Future<void> _copyLink(String label, String url) async {
    try {
      await Clipboard.setData(ClipboardData(text: url));
      if (mounted) showOrvaMessage(context, '$label copiado.');
    } catch (_) {
      if (mounted) {
        showOrvaMessage(context, 'Não foi possível copiar o link.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Sobre o Orva')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              _Reveal(
                animation: _entrance,
                index: 0,
                child: _HeroCard(animation: _entrance),
              ),
              const SizedBox(height: 22),
              _Reveal(
                animation: _entrance,
                index: 1,
                child: _AutomaticUpdateCard(
                  onOpenWeb: () => _openLink(orvaWebUrl),
                ),
              ),
              const SizedBox(height: 22),
              _Reveal(
                animation: _entrance,
                index: 1,
                child: _AppUpdateCard(
                  checking: _checkingUpdate,
                  installing: _installingUpdate,
                  result: _updateResult,
                  progress: _downloadProgress,
                  message: _installMessage,
                  onCheck: _checkUpdates,
                  onInstall: _installUpdate,
                  onOpenRelease: _openLink,
                ),
              ),
              const SizedBox(height: 22),
              _Reveal(
                animation: _entrance,
                index: 2,
                child: _LegalDocsCard(
                  onOpenTerms: () => _openLegalDocument(orvaTermsDocument),
                  onOpenPrivacy: () => _openLegalDocument(orvaPrivacyPolicy),
                ),
              ),
              const SizedBox(height: 22),
              _Reveal(
                animation: _entrance,
                index: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Notas de atualização',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'O que mudou nas versões mais recentes do Orva.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 12),
                    for (var i = 0; i < orvaReleaseNotes.length; i++) ...[
                      _ReleaseNoteCard(
                        note: orvaReleaseNotes[i],
                        initiallyExpanded: i == 0,
                      ),
                      if (i != orvaReleaseNotes.length - 1)
                        const SizedBox(height: 10),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 22),
              _Reveal(
                animation: _entrance,
                index: 4,
                child: _RepoCard(
                  onOpen: () => _openLink(orvaRepoUrl),
                  onCopy: () => _copyLink('Link do repositório', orvaRepoUrl),
                ),
              ),
              const SizedBox(height: 22),
              _Reveal(
                animation: _entrance,
                index: 5,
                child: _CreditsCard(
                  onOpenAuthor: () => _openLink(orvaAuthorUrl),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Reveal extends StatelessWidget {
  const _Reveal({
    required this.animation,
    required this.index,
    required this.child,
  });

  final Animation<double> animation;
  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        final start = (index * 0.08).clamp(0.0, 0.45);
        final end = (start + 0.55).clamp(0.0, 1.0);
        final progress = Interval(
          start,
          end,
          curve: Curves.easeOutCubic,
        ).transform(animation.value);
        return Opacity(
          opacity: progress,
          child: Transform.translate(
            offset: Offset(0, 18 * (1 - progress)),
            child: child,
          ),
        );
      },
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.animation});

  final Animation<double> animation;

  @override
  Widget build(BuildContext context) {
    final logoScale = Tween<double>(
      begin: 0.82,
      end: 1,
    ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutBack));
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [OrvaColors.primary900, OrvaColors.primary],
        ),
        boxShadow: [
          BoxShadow(
            color: OrvaColors.primary.withValues(alpha: 0.22),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -34,
            top: -42,
            child: Container(
              width: 150,
              height: 150,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.07),
              ),
            ),
          ),
          Positioned(
            right: 42,
            bottom: -56,
            child: Container(
              width: 118,
              height: 118,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.05),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    ScaleTransition(
                      scale: logoScale,
                      child: Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.16),
                          ),
                        ),
                        child: const Icon(
                          Icons.spa_outlined,
                          color: Colors.white,
                          size: 28,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Orva',
                            style: Theme.of(context).textTheme.headlineSmall
                                ?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Organize o dia. Registre o que importa.',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: Colors.white.withValues(alpha: 0.78),
                                ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _HeroChip(
                      icon: Icons.sell_outlined,
                      label: 'Versão $orvaVersion',
                    ),
                    const _HeroChip(
                      icon: Icons.lock_outline_rounded,
                      label: 'Local-first',
                    ),
                    const _HeroChip(
                      icon: Icons.devices_outlined,
                      label: 'Android · Web · iPhone',
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  'Um espaço calmo para planejar, registrar e evoluir com dados que ficam no seu dispositivo.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.white.withValues(alpha: 0.88),
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroChip extends StatelessWidget {
  const _HeroChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 14),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelMedium
                  ?.copyWith(color: Colors.white, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _AutomaticUpdateCard extends StatelessWidget {
  const _AutomaticUpdateCard({required this.onOpenWeb});

  final VoidCallback onOpenWeb;

  @override
  Widget build(BuildContext context) {
    final accent = OrvaColors.information;
    return OrvaSurface(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _IconBadge(icon: Icons.cloud_done_outlined, tint: accent),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Atualização automática',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'A versão web/PWA é publicada sozinha a cada envio para a branch main do GitHub.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'No iPhone, abra o link no Safari e toque em Compartilhar → Adicionar à Tela de Início.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 4),
                SelectableText(
                  orvaWebUrl,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: accent, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: onOpenWeb,
              icon: const Icon(Icons.open_in_new_rounded, size: 18),
              label: const Text('Abrir versão web/PWA'),
            ),
          ),
          Text(
            'Se uma versão antiga aparecer no navegador, recarregue a página para buscar a versão nova.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _AppUpdateCard extends StatelessWidget {
  const _AppUpdateCard({
    required this.checking,
    required this.installing,
    required this.result,
    required this.progress,
    required this.message,
    required this.onCheck,
    required this.onInstall,
    required this.onOpenRelease,
  });

  final bool checking;
  final bool installing;
  final AppUpdateCheckResult? result;
  final double? progress;
  final String? message;
  final VoidCallback onCheck;
  final void Function(AppUpdateInfo info) onInstall;
  final Future<void> Function(String url) onOpenRelease;

  @override
  Widget build(BuildContext context) {
    final accent = OrvaColors.primary;
    final info = result?.info;
    final available =
        result?.status == AppUpdateCheckStatus.available && info != null;
    final busy = checking || installing;
    return OrvaSurface(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _IconBadge(icon: Icons.system_update_outlined, tint: accent),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Atualizações do Orva',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Verifica no GitHub a versão mais recente e baixa o APK '
                      'direto no Android, sem abrir o navegador.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: busy ? null : onCheck,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: Text(
              checking ? 'Procurando atualizações...' : 'Procurar atualizações',
            ),
          ),
          if (message != null) ...[
            const SizedBox(height: 10),
            Text(message!, style: Theme.of(context).textTheme.bodySmall),
          ],
          if (result != null && !available) ...[
            const SizedBox(height: 10),
            Text(
              result!.message ??
                  'Você já está na versão mais recente ($orvaVersionName).',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
          if (available) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Nova versão disponível: ${info.latestVersion}',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  if (info.releaseTitle.trim().isNotEmpty &&
                      info.releaseTitle.trim() != info.latestVersion) ...[
                    const SizedBox(height: 2),
                    Text(
                      info.releaseTitle.trim(),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                  if (info.releaseNotes.trim().isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      info.releaseNotes.trim(),
                      maxLines: 6,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),
            if (installing) ...[
              LinearProgressIndicator(value: progress),
              const SizedBox(height: 4),
              Text(
                progress == null
                    ? 'Baixando atualização...'
                    : 'Baixando atualização: ${(progress! * 100).round()}%',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ] else ...[
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  FilledButton.icon(
                    onPressed: busy ? null : () => onInstall(info),
                    icon: const Icon(Icons.download_rounded, size: 18),
                    label: const Text('Baixar e instalar'),
                  ),
                  if (info.releaseUrl.isNotEmpty)
                    TextButton.icon(
                      onPressed: busy
                          ? null
                          : () => onOpenRelease(info.releaseUrl),
                      icon: const Icon(Icons.open_in_new_rounded, size: 16),
                      label: const Text('Ver no GitHub'),
                    ),
                ],
              ),
            ],
          ],
          const SizedBox(height: 8),
          Text(
            'A verificação só acontece quando você toca no botão. O arquivo '
            'baixado fica no cache do app e o Android pede sua confirmação '
            'antes de instalar.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _ReleaseNoteCard extends StatefulWidget {
  const _ReleaseNoteCard({required this.note, required this.initiallyExpanded});

  final OrvaReleaseNote note;
  final bool initiallyExpanded;

  @override
  State<_ReleaseNoteCard> createState() => _ReleaseNoteCardState();
}

class _ReleaseNoteCardState extends State<_ReleaseNoteCard> {
  late bool _expanded = widget.initiallyExpanded;

  @override
  void didUpdateWidget(covariant _ReleaseNoteCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.note.version != widget.note.version) {
      _expanded = widget.initiallyExpanded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final duration = OrvaMotion.resolve(context, OrvaMotion.base);
    final note = widget.note;
    return OrvaSurface(
      padding: const EdgeInsets.all(16),
      onTap: () => setState(() => _expanded = !_expanded),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: OrvaColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  note.version,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: OrvaColors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  note.date,
                  style: Theme.of(context).textTheme.bodySmall,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              AnimatedRotation(
                turns: _expanded ? 0.5 : 0,
                duration: duration,
                curve: Curves.easeOutCubic,
                child: const Icon(
                  Icons.expand_more_rounded,
                  color: OrvaColors.tertiaryText,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(note.title, style: Theme.of(context).textTheme.titleMedium),
          AnimatedSize(
            duration: duration,
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _expanded
                ? Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final item in note.items)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 7),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 6,
                                  height: 6,
                                  margin: const EdgeInsets.only(top: 7),
                                  decoration: BoxDecoration(
                                    color: OrvaColors.primary,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 9),
                                Expanded(
                                  child: Text(
                                    item,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

class _LegalDocsCard extends StatelessWidget {
  const _LegalDocsCard({
    required this.onOpenTerms,
    required this.onOpenPrivacy,
  });

  final VoidCallback onOpenTerms;
  final VoidCallback onOpenPrivacy;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Documentos legais',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 6),
        Text(
          'Termos de Uso e Política de Privacidade do Orva.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 12),
        OrvaSurface(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              _LegalRow(
                icon: Icons.gavel_outlined,
                title: orvaTermsDocument.title,
                subtitle: 'Versão ${orvaTermsDocument.version}',
                onTap: onOpenTerms,
              ),
              const Divider(height: 1),
              _LegalRow(
                icon: Icons.privacy_tip_outlined,
                title: orvaPrivacyPolicy.title,
                subtitle: 'Versão ${orvaPrivacyPolicy.version}',
                onTap: onOpenPrivacy,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _LegalRow extends StatelessWidget {
  const _LegalRow({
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
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Icon(icon, color: OrvaColors.primary, size: 21),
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
            const Icon(
              Icons.chevron_right_rounded,
              color: OrvaColors.tertiaryText,
            ),
          ],
        ),
      ),
    );
  }
}

class _RepoCard extends StatelessWidget {
  const _RepoCard({required this.onOpen, required this.onCopy});

  final VoidCallback onOpen;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final tint = OrvaColors.primary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Código e versões', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 6),
        Text(
          'O projeto é aberto para consulta no GitHub.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 12),
        OrvaSurface(
          onTap: onOpen,
          child: Row(
            children: [
              _IconBadge(icon: Icons.code_rounded, tint: tint),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Repositório no GitHub',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'github.com/guiguix7/Orva',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Copiar link do repositório',
                onPressed: onCopy,
                icon: const Icon(Icons.copy_rounded, size: 20),
              ),
              const Icon(
                Icons.open_in_new_rounded,
                size: 18,
                color: OrvaColors.tertiaryText,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CreditsCard extends StatelessWidget {
  const _CreditsCard({required this.onOpenAuthor});

  final VoidCallback onOpenAuthor;

  @override
  Widget build(BuildContext context) {
    final tint = OrvaColors.terracotta;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Créditos', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        OrvaSurface(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 54,
                    height: 54,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: tint.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      'GA',
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(color: tint, fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Desenvolvido por $orvaAuthorName',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Criador e mantenedor do Orva.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                'Feito com Flutter, cuidado e dados que ficam com você. Obrigado por usar o Orva.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: onOpenAuthor,
                icon: const Icon(Icons.person_outline_rounded, size: 18),
                label: const Text('GitHub do autor'),
              ),
              const SizedBox(height: 4),
              Text(
                'Animações suaves respeitam a opção "Reduzir movimento" do sistema.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _IconBadge extends StatelessWidget {
  const _IconBadge({required this.icon, required this.tint});

  final IconData icon;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(icon, color: tint, size: 23),
    );
  }
}
