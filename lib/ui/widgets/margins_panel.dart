import 'package:flutter/material.dart';

import '../../services/prefs.dart';

/// The page's margins, as in the redesign's appearance panel: − the width
/// +. Opened from the button beside the tabs; the open pages follow each
/// step at once.
Future<void> showMarginsPanel(BuildContext context) {
  const step = 8.0;
  return showDialog(
    context: context,
    barrierColor: Colors.transparent,
    builder: (context) => Align(
      alignment: Alignment.topRight,
      child: Padding(
        padding: const EdgeInsets.only(top: 48, right: 12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: Material(
            color: Theme.of(context).dialogTheme.backgroundColor,
            shape: Theme.of(context).dialogTheme.shape ??
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            elevation: 6,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 8, 8),
              child: ValueListenableBuilder<double>(
                valueListenable: Prefs.pageMargin,
                builder: (context, margin, _) {
                  void set(double v) => Prefs.pageMargin.value =
                      v.clamp(Prefs.minPageMargin, Prefs.maxPageMargin);
                  return Row(
                    children: [
                      Expanded(
                        child: Text('Margins',
                            style: Theme.of(context).textTheme.titleMedium),
                      ),
                      IconButton(
                        icon: const Icon(Icons.remove),
                        tooltip: 'Narrower margins',
                        onPressed: margin <= Prefs.minPageMargin
                            ? null
                            : () => set(margin - step),
                      ),
                      SizedBox(
                        width: 36,
                        child: Text('${margin.round()}',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.titleMedium),
                      ),
                      IconButton(
                        icon: const Icon(Icons.add),
                        tooltip: 'Wider margins',
                        onPressed: margin >= Prefs.maxPageMargin
                            ? null
                            : () => set(margin + step),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
