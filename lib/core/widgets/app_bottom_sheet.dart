// The app's bottom sheet (PLAN §3), from Stitch 10.1.1, 11.3 and 11.5.1:
// white, 24 top radius, a 40×4 handle, a title on the start side with a
// close button on the end side, over a navy 50% scrim.

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../theme/app_colors.dart';
import '../theme/app_shadows.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_tokens.dart';

/// The scrim behind sheets and dialogs: navy at 50%.
Color appScrimColor(BuildContext context) =>
    AppColors.of(context).navyDark.withValues(alpha: 0.5);

/// Opens [child] in an [AppBottomSheet] and returns what the sheet pops.
///
/// The sheet opens over the whole app, tab bar included. It grows with its
/// content up to 90% of the screen and moves up with the keyboard. Set [isDismissible] to `false` for a sheet that must
/// be answered. With [scrollable] `false` the sheet doesn't scroll [child]
/// itself: give it a `Column` with a `Flexible` list, so a header such as a
/// search field stays put while the list scrolls.
Future<T?> showAppSheet<T>({
  required BuildContext context,
  required Widget child,
  String? title,
  bool showClose = true,
  bool isDismissible = true,
  bool scrollable = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    // Over the tab bar too: the scrim covers the whole screen.
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    isDismissible: isDismissible,
    enableDrag: isDismissible,
    showDragHandle: false,
    backgroundColor: Colors.transparent,
    elevation: 0,
    barrierColor: appScrimColor(context),
    builder: (context) => AppBottomSheet(
      title: title,
      showClose: showClose,
      scrollable: scrollable,
      child: child,
    ),
  );
}

/// The sheet's frame: handle, optional title row, and [child].
class AppBottomSheet extends StatelessWidget {
  const AppBottomSheet({
    super.key,
    required this.child,
    this.title,
    this.showClose = true,
    this.scrollable = true,
  });

  final Widget child;

  /// Scrolls [child] when it's taller than the sheet. Turn it off when
  /// [child] scrolls its own list.
  final bool scrollable;

  /// The title, already translated.
  final String? title;

  /// Shows the close button in the title row.
  final bool showClose;

  /// The size of the drag handle.
  static const Size handleSize = Size(40, 4);

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final media = MediaQuery.of(context);
    final hasHeader = title != null || showClose;

    return Padding(
      // Rises with the keyboard (OTP and search sheets).
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: media.size.height * 0.9),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: AppRadius.rSheet,
            boxShadow: AppShadows.of(context).l3,
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                12,
                AppSpacing.md,
                AppSpacing.xl,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      key: const ValueKey('sheetHandle'),
                      width: handleSize.width,
                      height: handleSize.height,
                      decoration: BoxDecoration(
                        color: colors.outlineVariant,
                        borderRadius: AppRadius.rFull,
                      ),
                    ),
                  ),
                  SizedBox(height: hasHeader ? AppSpacing.sm : AppSpacing.md),
                  if (hasHeader) ...[
                    Row(
                      children: [
                        Expanded(
                          child: title == null
                              ? const SizedBox()
                              : Semantics(
                                  header: true,
                                  child: Text(
                                    title!,
                                    style: AppTextStyles.headlineMd.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: colors.textPrimary,
                                    ),
                                  ),
                                ),
                        ),
                        if (showClose)
                          IconButton(
                            tooltip: MaterialLocalizations.of(context)
                                .closeButtonTooltip,
                            onPressed: () => Navigator.of(context).maybePop(),
                            icon: Icon(
                              Symbols.close,
                              size: 22,
                              color: colors.textMuted,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  Flexible(
                    child: scrollable
                        ? SingleChildScrollView(child: child)
                        : child,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
