import 'package:flutter/material.dart';

import '../../theme/design_tokens.dart';

/// Lascia spazio al titolo quando orario e priorità occuperebbero la riga.
class AgendaEntryText extends StatelessWidget {
  const AgendaEntryText({
    super.key,
    required this.title,
    required this.details,
  });

  final Text title;
  final List<Widget> details;

  @override
  Widget build(BuildContext context) {
    if (details.isEmpty) return title;

    final minInline =
        MediaQuery.textScalerOf(context).scale(details.length > 1 ? 270 : 220);
    return LayoutBuilder(
      builder: (context, constraints) {
        final metadata = Wrap(
          alignment: WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpacing.s,
          runSpacing: AppSpacing.xs,
          children: details,
        );
        if (constraints.maxWidth < minInline) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.xs,
            children: [title, metadata],
          );
        }
        return Row(
          spacing: AppSpacing.s,
          children: [
            Expanded(child: title),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: constraints.maxWidth * .52),
              child: metadata,
            ),
          ],
        );
      },
    );
  }
}
