import 'package:flutter/material.dart';

/// Tiene fermi i comandi quando c'è spazio per lavorare. Con poco spazio
/// sopra la tastiera si può scorrere anche la testata.
class ItemFormViewport extends StatelessWidget {
  const ItemFormViewport({super.key, required this.header, required this.body});

  final Widget header;
  final Widget body;

  @override
  Widget build(BuildContext context) => Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(context).bottom +
            MediaQuery.paddingOf(context).bottom,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxHeight <
              MediaQuery.textScalerOf(context).scale(240);
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!compact) header,
              Flexible(
                child: SingleChildScrollView(
                  child: compact ? Column(children: [header, body]) : body,
                ),
              ),
            ],
          );
        },
      ));
}
