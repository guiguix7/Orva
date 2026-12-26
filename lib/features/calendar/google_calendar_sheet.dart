import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/database/orva_repository.dart';
import '../../core/integrations/google_calendar.dart';
import '../../core/theme/orva_theme.dart';
import '../../core/theme/orva_tokens.dart';
import '../../core/widgets/orva_widgets.dart';

final googleCalendarServiceProvider = Provider<GoogleCalendarGateway>((ref) {
  return GoogleCalendarService(ref.watch(repositoryProvider));
});

Future<bool?> showGoogleCalendarSheet(
  BuildContext context, {
  required DateTime selectedDate,
  required Future<void> Function() onChanged,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) =>
        GoogleCalendarSheet(selectedDate: selectedDate, onChanged: onChanged),
  );
}

/// Optional Google Calendar panel. It is the single consent point for the
/// integration: nothing is requested or read from Google until the user taps
/// Connect, and the token stays in memory for this session only.
class GoogleCalendarSheet extends ConsumerStatefulWidget {
  const GoogleCalendarSheet({
    super.key,
    required this.selectedDate,
    this.onChanged,
  });

  final DateTime selectedDate;
  final Future<void> Function()? onChanged;

  @override
  ConsumerState<GoogleCalendarSheet> createState() =>
      _GoogleCalendarSheetState();
}

class _GoogleCalendarSheetState extends ConsumerState<GoogleCalendarSheet> {
  final _titleController = TextEditingController();
  final _clientIdController = TextEditingController();
  late DateTime _date;
  TimeOfDay _start = const TimeOfDay(hour: 9, minute: 0);
  TimeOfDay _end = const TimeOfDay(hour: 10, minute: 0);
  bool _loadingConfig = true;
  bool _preparing = true;
  bool _busy = false;
  bool _showAdvanced = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _date = DateTime(
      widget.selectedDate.year,
      widget.selectedDate.month,
      widget.selectedDate.day,
    );
    _loadConfig();
    unawaited(_prepare());
  }

  Future<void> _prepare() async {
    try {
      await ref.read(googleCalendarServiceProvider).prepare();
    } catch (_) {
      // Preparation errors are shown when the user taps Connect.
    } finally {
      if (mounted) setState(() => _preparing = false);
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _clientIdController.dispose();
    super.dispose();
  }

  Future<void> _loadConfig() async {
    try {
      final value = await ref
          .read(repositoryProvider)
          .getSetting(googleCalendarClientIdSetting);
      if (!mounted) return;
      setState(() {
        _clientIdController.text = value ?? '';
        _loadingConfig = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingConfig = false);
    }
  }

  Future<void> _saveClientId() async {
    setState(() => _busy = true);
    try {
      await ref
          .read(repositoryProvider)
          .setSetting(
            googleCalendarClientIdSetting,
            _clientIdController.text.trim(),
          );
      await ref.read(googleCalendarServiceProvider).prepare();
      if (!mounted) return;
      setState(() => _error = null);
      showOrvaMessage(context, 'ID do cliente salvo neste dispositivo.');
    } on GoogleCalendarException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (error) {
      if (mounted) showOrvaError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _connect() async {
    if (_busy || _preparing) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(googleCalendarServiceProvider).connect();
      await widget.onChanged?.call();
      if (!mounted) return;
      showOrvaMessage(context, 'Google Agenda conectado.');
    } on GoogleCalendarException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Não foi possível conectar ao Google Agenda agora.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _disconnect() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(googleCalendarServiceProvider).disconnect();
      await widget.onChanged?.call();
      if (!mounted) return;
      showOrvaMessage(context, 'Google Agenda desconectado.');
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Não foi possível desconectar o Google Agenda agora.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 5, 12, 31),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _date = DateTime(picked.year, picked.month, picked.day);
      _error = null;
    });
  }

  Future<void> _pickTime({required bool start}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: start ? _start : _end,
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (start) {
        _start = picked;
      } else {
        _end = picked;
      }
      _error = null;
    });
  }

  Future<void> _createEvent() async {
    if (_busy) return;
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      setState(() => _error = 'Informe um título para o evento.');
      return;
    }
    final start = DateTime(
      _date.year,
      _date.month,
      _date.day,
      _start.hour,
      _start.minute,
    );
    final end = DateTime(
      _date.year,
      _date.month,
      _date.day,
      _end.hour,
      _end.minute,
    );
    if (!end.isAfter(start)) {
      setState(() => _error = 'O horário final deve ser depois do inicial.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(googleCalendarServiceProvider)
          .createEvent(title: title, start: start, end: end);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on GoogleCalendarException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Não foi possível criar o evento agora.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _timeLabel(TimeOfDay time) =>
      '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final service = ref.watch(googleCalendarServiceProvider);
    final connected = service.isConnected;
    final dateLabel = DateFormat(
      "EEE, d 'de' MMM",
      'pt_BR',
    ).format(_date).replaceAll('.', '');
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.9,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: OrvaColors.information.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.event_available_rounded,
                        color: OrvaColors.information,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Google Agenda',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          Text(
                            'Opcional · gratuito · sem cobranças no Orva',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'Quando conectado, o Orva lê e cria eventos no seu calendário principal. Você pode desconectar a qualquer momento.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: OrvaColors.error.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(OrvaRadius.md),
                      border: Border.all(
                        color: OrvaColors.error.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.error_outline_rounded,
                          color: OrvaColors.error,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _error!,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: OrvaColors.error),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                if (!connected) ...[
                  Row(
                    children: [
                      const Icon(
                        Icons.link_off_rounded,
                        size: 18,
                        color: OrvaColors.tertiaryText,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Não conectado',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Conecte sua conta Google para ver seus eventos junto com a rotina e criar eventos em qualquer dia.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _busy || _preparing ? null : _connect,
                      icon: _busy || _preparing
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.link_rounded, size: 20),
                      label: Text(
                        _preparing
                            ? 'Preparando Google…'
                            : 'Conectar Google Agenda',
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: OrvaColors.information.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(OrvaRadius.md),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.info_outline_rounded,
                          size: 18,
                          color: OrvaColors.information,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'O Google pode mostrar o aviso "app não verificado" enquanto o projeto estiver em modo de teste. Para continuar, toque em Avançado → Acessar projeto (não seguro). Use a mesma conta cadastrada como usuário de teste no Google Cloud.',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(height: 1.4),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),
                  TextButton.icon(
                    onPressed: _busy
                        ? null
                        : () => setState(() => _showAdvanced = !_showAdvanced),
                    icon: Icon(
                      _showAdvanced
                          ? Icons.expand_less_rounded
                          : Icons.expand_more_rounded,
                      size: 20,
                    ),
                    label: const Text('Configuração avançada'),
                  ),
                  if (_showAdvanced) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Opcional. O projeto Orva já tem um ID de cliente padrão. Use outro ID se tiver criado seu próprio cliente OAuth Web no Google Cloud. Para funcionar de graça, ative a Google Calendar API no projeto (sem faturamento) e autorize a origem do app no cliente OAuth.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _clientIdController,
                      enabled: !_loadingConfig,
                      decoration: const InputDecoration(
                        labelText: 'ID do cliente OAuth (opcional)',
                        hintText: 'Deixe vazio para usar o padrão do Orva',
                      ),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: _busy || _loadingConfig ? null : _saveClientId,
                      child: const Text('Salvar ID do cliente'),
                    ),
                  ],
                ] else ...[
                  Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: const BoxDecoration(
                          color: OrvaColors.success,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Conectado nesta sessão',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                      TextButton(
                        onPressed: _busy ? null : _disconnect,
                        child: const Text('Desconectar'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Divider(height: 1),
                  const SizedBox(height: 16),
                  Text(
                    'Criar evento no Google',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'O evento será criado no calendário principal da sua conta Google.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _titleController,
                    enabled: !_busy,
                    textCapitalization: TextCapitalization.sentences,
                    textInputAction: TextInputAction.done,
                    decoration: const InputDecoration(
                      labelText: 'Título do evento',
                      hintText: 'Ex.: Dentista, reunião, consulta',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _busy ? null : _pickDate,
                        icon: const Icon(
                          Icons.calendar_today_outlined,
                          size: 17,
                        ),
                        label: Text(dateLabel),
                      ),
                      OutlinedButton.icon(
                        onPressed: _busy ? null : () => _pickTime(start: true),
                        icon: const Icon(Icons.schedule_rounded, size: 17),
                        label: Text('Início ${_timeLabel(_start)}'),
                      ),
                      OutlinedButton.icon(
                        onPressed: _busy ? null : () => _pickTime(start: false),
                        icon: const Icon(Icons.schedule_rounded, size: 17),
                        label: Text('Fim ${_timeLabel(_end)}'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _busy ? null : _createEvent,
                      icon: _busy
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.add_rounded, size: 20),
                      label: const Text('Criar evento no Google Agenda'),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: _busy
                        ? null
                        : () => Navigator.of(context).pop(false),
                    child: const Text('Fechar'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
