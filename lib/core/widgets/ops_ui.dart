import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/utils/currency_formatter.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/features/finance/presentation/widgets/finance_navigation.dart';

/// Shared building blocks for the couriers supervisor and traffic manager
/// screens (cards, chips, stat tiles, sheets, load states). Colors come only
/// from [AppColors]; cards are solid `surface`, sheets solid `background`.

bool isArabic(BuildContext context) => Localizations.localeOf(context).languageCode == 'ar';

/// Arabic / English text for a string.
String tr(BuildContext context, String ar, String en) => isArabic(context) ? ar : en;

/// Space under page content for the floating bottom bar and the wave.
const double kOpsBottomGap = 110;

String money(num value, {bool decimals = false}) =>
    CurrencyFormatter.format(value.toDouble(), showDecimals: decimals);

String twoDigits(int n) => n.toString().padLeft(2, '0');

String timeOf(DateTime? at) => at == null ? '' : '${twoDigits(at.hour)}:${twoDigits(at.minute)}';

String dateOf(DateTime? at) => at == null ? '' : '${at.year}/${twoDigits(at.month)}/${twoDigits(at.day)}';

/// "5 min ago" style.
String ago(BuildContext context, DateTime? at) {
  if (at == null) return '';
  final diff = DateTime.now().difference(at);
  if (diff.inSeconds < 60) return tr(context, 'دلوقتي', 'now');
  if (diff.inMinutes < 60) return tr(context, 'من ${diff.inMinutes} د', '${diff.inMinutes} min ago');
  if (diff.inHours < 24) return tr(context, 'من ${diff.inHours} س', '${diff.inHours} h ago');
  return dateOf(at);
}

String initialsOf(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '؟';
  if (parts.length == 1) return parts.first.characters.first;
  return '${parts[0].characters.first} ${parts[1].characters.first}';
}

class OpsCard extends StatelessWidget {
  const OpsCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.margin = const EdgeInsets.only(bottom: 12),
    this.onTap,
    this.color,
    this.borderColor,
    this.dark = false,
    this.focused = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final VoidCallback? onTap;
  final Color? color;
  final Color? borderColor;

  /// The navy hero card (e.g. the selected order, the wallet).
  final bool dark;

  /// The item a notification opened this screen for: outlined in navy.
  final bool focused;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(18);
    final fill = dark ? AppColors.primaryDark : (color ?? AppColors.surface);
    return Padding(
      padding: margin,
      child: Material(
        color: fill,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: radius,
              gradient: !dark && color == null ? AppColors.blueFill : null,
              border: focused
                  ? Border.all(color: AppColors.primaryDark, width: 1.8)
                  : Border.all(color: borderColor ?? (dark ? fill : AppColors.cardBorder)),
            ),
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }
}

/// Text colors on the navy card.
Color get onDark => Colors.white;
Color get onDarkMuted => Colors.white.withValues(alpha: 0.72);

class OpsStatTile extends StatelessWidget {
  const OpsStatTile({
    super.key,
    required this.value,
    required this.label,
    this.color,
    this.highlighted = false,
    this.onTap,
  });

  final String value;
  final String label;
  final Color? color;
  final bool highlighted;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return OpsCard(
      margin: EdgeInsets.zero,
      dark: highlighted,
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: highlighted ? onDark : (color ?? AppColors.ink),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11, color: highlighted ? onDarkMuted : AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}

/// A row of equal stat tiles.
class OpsStatsRow extends StatelessWidget {
  const OpsStatsRow({super.key, required this.tiles});
  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          for (var i = 0; i < tiles.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(child: tiles[i]),
          ],
        ],
      );
}

class OpsChipData {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int? count;
  const OpsChipData(this.label, {required this.selected, required this.onTap, this.count});
}

/// Pill filters in a horizontal scroll.
class OpsChips extends StatelessWidget {
  const OpsChips({super.key, required this.chips, this.padding = const EdgeInsets.only(bottom: 12)});

  final List<OpsChipData> chips;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final chip in chips)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: OpsPill(
                  label: chip.count == null ? chip.label : '${chip.label} · ${chip.count}',
                  selected: chip.selected,
                  onTap: chip.onTap,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class OpsPill extends StatelessWidget {
  const OpsPill({super.key, required this.label, required this.selected, this.onTap, this.icon});

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? Colors.white : AppColors.ink;
    return Material(
      color: selected ? AppColors.primaryDark : AppColors.surface,
      shape: StadiumBorder(side: BorderSide(color: selected ? AppColors.primaryDark : AppColors.cardBorder)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[Icon(icon, size: 15, color: fg), const SizedBox(width: 4)],
              Text(label, style: TextStyle(color: fg, fontSize: 12.5, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }
}

enum OpsTone { neutral, info, success, warning, danger, dark }

Color toneColor(OpsTone tone) => switch (tone) {
      OpsTone.info => AppColors.info,
      OpsTone.success => AppColors.success,
      OpsTone.warning => AppColors.warningDark,
      OpsTone.danger => AppColors.danger,
      OpsTone.dark => AppColors.primaryDark,
      OpsTone.neutral => AppColors.textSecondary,
    };

Color toneFill(OpsTone tone) => switch (tone) {
      OpsTone.info => AppColors.infoLight,
      OpsTone.success => AppColors.successLight,
      OpsTone.warning => AppColors.warningLight,
      OpsTone.danger => AppColors.dangerLight,
      OpsTone.dark => AppColors.primaryDark,
      OpsTone.neutral => AppColors.surfaceMuted,
    };

/// Small status label.
class OpsBadge extends StatelessWidget {
  const OpsBadge(this.text, {super.key, this.tone = OpsTone.neutral, this.icon});

  final String text;
  final OpsTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final fg = tone == OpsTone.dark ? Colors.white : toneColor(tone);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: toneFill(tone), borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 12, color: fg), const SizedBox(width: 3)],
          // Flexible: a long label wraps on narrow screens or large text instead of overflowing.
          Flexible(child: Text(text, style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.w700))),
        ],
      ),
    );
  }
}

enum OpsButtonKind { primary, warning, danger, tonal, outline, dangerSolid }

class OpsButton extends StatelessWidget {
  const OpsButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.kind = OpsButtonKind.primary,
    this.icon,
    this.busy = false,
    this.height = 46,
  });

  final String label;
  final VoidCallback? onPressed;
  final OpsButtonKind kind;
  final IconData? icon;
  final bool busy;
  final double height;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, border) = switch (kind) {
      OpsButtonKind.primary => (AppColors.primaryDark, Colors.white, AppColors.primaryDark),
      OpsButtonKind.warning => (AppColors.warningLight, AppColors.warningDark, AppColors.warningBorder),
      OpsButtonKind.danger => (AppColors.dangerLight, AppColors.danger, AppColors.dangerBorder),
      OpsButtonKind.dangerSolid => (AppColors.danger, Colors.white, AppColors.danger),
      OpsButtonKind.tonal => (AppColors.infoLight, AppColors.ink, AppColors.infoBorder),
      OpsButtonKind.outline => (AppColors.surface, AppColors.ink, AppColors.cardBorder),
    };
    final enabled = onPressed != null && !busy;
    return SizedBox(
      height: height,
      child: FilledButton(
        onPressed: enabled ? onPressed : null,
        style: FilledButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: fg,
          disabledBackgroundColor: bg.withValues(alpha: 0.45),
          disabledForegroundColor: fg.withValues(alpha: 0.6),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: border),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
        ),
        child: busy
            ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: fg))
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[Icon(icon, size: 18), const SizedBox(width: 6)],
                  Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
                ],
              ),
      ),
    );
  }
}

/// Buttons side by side with equal widths.
class OpsButtonRow extends StatelessWidget {
  const OpsButtonRow({super.key, required this.children, this.flex});
  final List<Widget> children;
  final List<int>? flex;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(flex: flex?[i] ?? 1, child: children[i]),
          ],
        ],
      );
}

class OpsSectionTitle extends StatelessWidget {
  const OpsSectionTitle(this.title, {super.key, this.trailing, this.padding = const EdgeInsets.only(bottom: 10, top: 4)});

  final String title;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Padding(
        padding: padding,
        child: Row(
          children: [
            Expanded(
              child: Text(title, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: AppColors.ink)),
            ),
            if (trailing != null) trailing!,
          ],
        ),
      );
}

class OpsAvatar extends StatelessWidget {
  const OpsAvatar({super.key, required this.name, this.image, this.size = 44, this.dot, this.dark = false});

  final String name;
  final String? image;
  final double size;

  /// Online / state dot color.
  final Color? dot;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final url = (image ?? '').trim();
    final avatar = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: dark ? Colors.white.withValues(alpha: 0.12) : AppColors.infoLight,
        borderRadius: BorderRadius.circular(size * 0.32),
        image: url.startsWith('http') ? DecorationImage(image: NetworkImage(url), fit: BoxFit.cover) : null,
      ),
      alignment: Alignment.center,
      child: url.startsWith('http')
          ? null
          : Text(
              initialsOf(name),
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: size * 0.34,
                color: dark ? Colors.white : AppColors.ink,
              ),
            ),
    );
    if (dot == null) return avatar;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        avatar,
        PositionedDirectional(
          bottom: -2,
          end: -2,
          child: Container(
            width: 13,
            height: 13,
            decoration: BoxDecoration(
              color: dot,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.surface, width: 2),
            ),
          ),
        ),
      ],
    );
  }
}

/// Info note (blue box) under forms.
class OpsNote extends StatelessWidget {
  const OpsNote(this.text, {super.key, this.tone = OpsTone.info, this.margin = const EdgeInsets.only(bottom: 12)});
  final String text;
  final OpsTone tone;
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        margin: margin,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: toneFill(tone),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(text, style: TextStyle(color: toneColor(tone), fontSize: 12.5, height: 1.6)),
      );
}

class OpsField extends StatelessWidget {
  const OpsField({
    super.key,
    required this.label,
    this.controller,
    this.hint,
    this.maxLines = 1,
    this.keyboardType,
    this.suffix,
    this.obscure = false,
    this.onChanged,
    this.required = false,
    this.readOnly = false,
    this.onTap,
    this.textDirection,
    this.inputFormatters,
    this.errorText,
  });

  final String label;
  final TextEditingController? controller;
  final String? hint;
  final int maxLines;
  final TextInputType? keyboardType;
  final String? suffix;
  final bool obscure;
  final ValueChanged<String>? onChanged;
  final bool required;
  final bool readOnly;
  final VoidCallback? onTap;
  final TextDirection? textDirection;
  final List<TextInputFormatter>? inputFormatters;

  /// Shown under the field (e.g. a wrong email format).
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(children: [
              TextSpan(text: label),
              if (required) TextSpan(text: ' *', style: TextStyle(color: AppColors.danger)),
            ]),
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: AppColors.ink),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: controller,
            maxLines: obscure ? 1 : maxLines,
            keyboardType: keyboardType,
            obscureText: obscure,
            onChanged: onChanged,
            readOnly: readOnly,
            onTap: onTap,
            textDirection: textDirection,
            inputFormatters: inputFormatters,
            decoration: InputDecoration(
              hintText: hint,
              errorText: errorText,
              suffixText: suffix,
              filled: true,
              fillColor: AppColors.surface,
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: AppColors.cardBorder),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: AppColors.cardBorder),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: AppColors.primaryDark, width: 1.4),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class OpsSearchField extends StatelessWidget {
  const OpsSearchField({super.key, required this.hint, required this.onChanged, this.controller});
  final String hint;
  final ValueChanged<String> onChanged;
  final TextEditingController? controller;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: controller,
          onChanged: onChanged,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: Icon(Icons.search, color: AppColors.textSecondary),
            filled: true,
            fillColor: AppColors.surface,
            contentPadding: const EdgeInsets.symmetric(vertical: 12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: AppColors.cardBorder),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: AppColors.cardBorder),
            ),
          ),
        ),
      );
}

/// Choice tiles (chips that can wrap), single or multi select.
class OpsChoiceWrap extends StatelessWidget {
  const OpsChoiceWrap({super.key, required this.options, required this.isSelected, required this.onTap});

  final List<String> options;
  final bool Function(String) isSelected;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final o in options) OpsPill(label: o, selected: isSelected(o), onTap: () => onTap(o)),
          ],
        ),
      );
}

/// Two-to-four way segmented switch (e.g. hold / reject).
class OpsSegmented extends StatelessWidget {
  const OpsSegmented({super.key, required this.labels, required this.index, required this.onChanged, this.selectedColor});

  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;
  final Color? selectedColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  decoration: BoxDecoration(
                    color: i == index ? (selectedColor ?? AppColors.primaryDark) : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    labels[i],
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: i == index
                          ? (selectedColor == null ? Colors.white : AppColors.ink)
                          : AppColors.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class OpsEmpty extends StatelessWidget {
  const OpsEmpty({super.key, required this.text, this.icon = Icons.inbox_outlined});
  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
        child: Column(
          children: [
            Icon(icon, size: 44, color: AppColors.textMuted),
            const SizedBox(height: 10),
            Text(text, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
          ],
        ),
      );
}

class OpsErrorView extends StatelessWidget {
  const OpsErrorView({super.key, required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
        child: Column(
          children: [
            Icon(Icons.cloud_off_outlined, size: 44, color: AppColors.danger),
            const SizedBox(height: 10),
            Text(message, textAlign: TextAlign.center, style: TextStyle(color: AppColors.ink)),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: Text(tr(context, 'إعادة المحاولة', 'Retry')),
            ),
          ],
        ),
      );
}

/// Shows a [RemoteCubit]'s state: spinner, error with retry, or [builder]
/// inside a pull-to-refresh list with the bottom gap.
class OpsRemoteList<T> extends StatelessWidget {
  const OpsRemoteList({
    super.key,
    required this.cubit,
    required this.builder,
    this.header = const [],
    this.padding = const EdgeInsets.fromLTRB(14, 10, 14, kOpsBottomGap),
  });

  final RemoteCubit<T> cubit;
  final List<Widget> Function(BuildContext context, T data) builder;

  /// Widgets shown above the content in every state (filters, search).
  final List<Widget> header;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<RemoteCubit<T>, RemoteState<T>>(
      bloc: cubit,
      builder: (context, state) {
        final children = switch (state) {
          RemoteLoading<T>() => [
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 60),
                child: Center(child: CircularProgressIndicator()),
              ),
            ],
          RemoteFailed<T>(:final message) => [OpsErrorView(message: message, onRetry: cubit.load)],
          RemoteLoaded<T>(:final data, :final refreshing) => [
              if (refreshing) const LinearProgressIndicator(minHeight: 2),
              ...builder(context, data),
            ],
        };
        return BrandRefreshIndicator(
          onRefresh: cubit.load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: padding,
            children: [...header, ...children],
          ),
        );
      },
    );
  }
}

/// A pushed page with the floating top bar and a back button.
class OpsPage extends StatelessWidget {
  const OpsPage({super.key, required this.title, this.subtitle, required this.body, this.actions = const []});

  final String title;
  final String? subtitle;
  final Widget body;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffold,
      extendBody: true,
      appBar: FinancePageAppBar(
        title: title,
        subtitle: subtitle,
        showLanguageToggle: false,
        showBackButton: true,
        onBackPressed: () => Navigator.of(context).maybePop(),
        additionalActions: actions,
      ),
      body: body,
    );
  }
}

/// [OpsPage] لوحدها، أو المحتوى بس لما الشاشة معروضة كتبويب جوه شاشة تانية (embedded).
Widget opsPageOrBody({
  required bool embedded,
  required String title,
  String? subtitle,
  required Widget body,
  List<Widget> actions = const [],
}) =>
    embedded ? body : OpsPage(title: title, subtitle: subtitle, body: body, actions: actions);

Future<T?> pushPage<T>(BuildContext context, Widget page) =>
    Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => page));

/// Bottom sheet on the solid `background` color with a drag handle; the dark
/// layer behind it is the barrier.
Future<T?> showOpsSheet<T>(BuildContext context, WidgetBuilder builder) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.background,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
    builder: (sheetContext) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(sheetContext).bottom),
      child: builder(sheetContext),
    ),
  );
}

/// Standard sheet layout: handle, icon + title + subtitle, scrollable body,
/// actions at the bottom.
class OpsSheetBody extends StatelessWidget {
  const OpsSheetBody({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.iconTone = OpsTone.info,
    required this.children,
    this.actions = const [],
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final OpsTone iconTone;
  final List<Widget> children;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.88),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 10),
          Container(
            width: 44,
            height: 5,
            decoration: BoxDecoration(color: AppColors.borderMedium, borderRadius: BorderRadius.circular(4)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
            child: Row(
              children: [
                if (icon != null) ...[
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(color: toneFill(iconTone), borderRadius: BorderRadius.circular(14)),
                    child: Icon(icon, color: toneColor(iconTone)),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: AppColors.ink)),
                      if (subtitle != null)
                        Text(subtitle!, style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
            ),
          ),
          if (actions.isNotEmpty)
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 12),
                child: OpsButtonRow(children: actions, flex: actions.length == 2 ? const [2, 1] : null),
              ),
            ),
        ],
      ),
    );
  }
}

/// Label above a group of controls in a form or sheet.
class OpsLabel extends StatelessWidget {
  const OpsLabel(this.text, {super.key, this.required = false, this.trailing});
  final String text;
  final bool required;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8, top: 2),
        child: Row(
          children: [
            Expanded(
              child: Text.rich(
                TextSpan(children: [
                  TextSpan(text: text),
                  if (required) TextSpan(text: ' *', style: TextStyle(color: AppColors.danger)),
                ]),
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: AppColors.ink),
              ),
            ),
            if (trailing != null) trailing!,
          ],
        ),
      );
}

/// Label/value pair for detail grids.
class OpsInfo extends StatelessWidget {
  const OpsInfo(this.label, this.value, {super.key, this.dark = false});
  final String label;
  final String value;
  final bool dark;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 11, color: dark ? onDarkMuted : AppColors.textSecondary)),
          const SizedBox(height: 2),
          Text(
            value.isEmpty ? '—' : value,
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: dark ? onDark : AppColors.ink),
          ),
        ],
      );
}

/// A settings-style row (icon, title, hint, chevron).
class OpsMenuTile extends StatelessWidget {
  const OpsMenuTile({super.key, required this.icon, required this.title, this.hint, this.onTap, this.danger = false, this.badge});
  final IconData icon;
  final String title;
  final String? hint;
  final VoidCallback? onTap;
  final bool danger;
  final int? badge;

  @override
  Widget build(BuildContext context) {
    final color = danger ? AppColors.danger : AppColors.ink;
    return ListTile(
      onTap: onTap,
      leading: Icon(icon, color: color),
      title: Text(title, style: TextStyle(fontWeight: FontWeight.w700, color: color, fontSize: 14)),
      // The hint goes under the title: in the trailing slot a long hint took all the width and
      // squeezed the title into one letter per line.
      subtitle: hint == null
          ? null
          : Text(hint!, maxLines: 2, overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if ((badge ?? 0) > 0) ...[
            const SizedBox(width: 6),
            OpsBadge('${badge!}', tone: OpsTone.danger),
          ],
          if (!danger) Icon(Icons.chevron_left, color: AppColors.textMuted),
        ],
      ),
    );
  }
}

/// Runs an action, shows the server message, returns whether it succeeded.
Future<bool> runAction(
  BuildContext context,
  Future<({bool ok, String message})> Function() action, {
  String? successFallback,
}) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  final result = await action();
  final text = result.message.isNotEmpty
      ? result.message
      : (result.ok ? (successFallback ?? tr(context, 'تم', 'Done')) : tr(context, 'حصل خطأ', 'Something went wrong'));
  messenger?.showSnackBar(
    SnackBar(
      content: Text(text),
      backgroundColor: result.ok ? AppColors.success : AppColors.danger,
    ),
  );
  return result.ok;
}
