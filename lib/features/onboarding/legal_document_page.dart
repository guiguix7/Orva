import 'package:flutter/material.dart';

import '../../core/theme/orva_theme.dart';
import '../../core/widgets/orva_widgets.dart';
import 'legal_documents.dart';

/// Full legal document viewer used during onboarding and from "Sobre o Orva".
class LegalDocumentPage extends StatelessWidget {
  const LegalDocumentPage({super.key, required this.document});

  final OrvaLegalDocument document;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(document.title)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              OrvaSurface(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Icon(
                      Icons.gavel_outlined,
                      color: OrvaColors.primary,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Versão ${document.version} · Atualizado em ${document.updatedAt}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              for (final section in document.sections) ...[
                Text(
                  section.heading,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                for (final paragraph in section.paragraphs) ...[
                  Text(
                    paragraph,
                    style: Theme.of(context).textTheme.bodyMedium
                        ?.copyWith(height: 1.5),
                  ),
                  const SizedBox(height: 10),
                ],
                const SizedBox(height: 10),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
