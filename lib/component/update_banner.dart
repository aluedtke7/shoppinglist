import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:shoppinglist/component/i18n_util.dart';
import 'package:shoppinglist/provider/update_provider.dart';

/// Offers a new release at the bottom of every page. Empty when there is none or the platform has no updates.
class UpdateBanner extends StatelessWidget {
  const UpdateBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final updates = context.watch<UpdateProvider?>();
    final update = updates?.available;
    // Leave the space to the keyboard while typing.
    if (updates == null || update == null || MediaQuery.viewInsetsOf(context).bottom > 0) {
      return const SizedBox.shrink();
    }

    final scheme = Theme.of(context).colorScheme;
    final progress = updates.progress;

    return Material(
      color: scheme.primaryContainer,
      textStyle: Theme.of(context)
          .textTheme
          .bodyMedium
          ?.copyWith(fontWeight: FontWeight.w600, color: scheme.onPrimaryContainer),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
        child: progress != null
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 8,
                children: [
                  Text(i18n(context).update_downloading(progress)),
                  LinearProgressIndicator(value: progress / 100),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(updates.hasFailed ? i18n(context).update_failed : i18n(context).update_available(update.version)),
                  OverflowBar(
                    alignment: MainAxisAlignment.end,
                    spacing: 8,
                    children: [
                      TextButton(
                        onPressed: updates.dismiss,
                        style: TextButton.styleFrom(foregroundColor: scheme.onPrimaryContainer),
                        child: Text(i18n(context).update_later),
                      ),
                      FilledButton(onPressed: updates.install, child: Text(i18n(context).update_install)),
                    ],
                  ),
                ],
              ),
      ),
    );
  }
}
