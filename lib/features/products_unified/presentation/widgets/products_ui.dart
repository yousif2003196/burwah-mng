import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/messaging/presentation/widgets/direct_chat.dart';
import 'package:barwah_app/features/products_unified/data/products_models.dart';

/// ألوان شارة «جديد / مستعمل»: ثابتة ومنفصلة عن ألوان حالة الطلب.
({Color text, Color fill, Color border, Color bar}) conditionColors(bool used) => used
    ? (
        text: AppColors.isDark ? AppColors.purple : const Color(0xFF4338CA),
        fill: AppColors.isDark ? AppColors.purple.withValues(alpha: 0.18) : const Color(0xFFEEF0FF),
        border: AppColors.purple.withValues(alpha: 0.4),
        bar: AppColors.purple,
      )
    : (
        text: AppColors.infoDark,
        fill: AppColors.infoLight,
        border: AppColors.info.withValues(alpha: 0.35),
        bar: AppColors.info,
      );

String conditionLabel(BuildContext context, bool used) =>
    used ? tr(context, 'مستعمل', 'Used') : tr(context, 'جديد', 'New');

/// النص الثانوي: في الوضع الغامق الكروت زرقا فاتحة، فالرمادي العادي مش بيبان عليها.
Color get noteText => AppColors.isDark ? const Color(0xFFDCE5FA) : AppColors.textSecondary;
Color get faintText => AppColors.isDark ? const Color(0xFFC9D6F5) : AppColors.textMuted;

class ConditionBadge extends StatelessWidget {
  const ConditionBadge({super.key, required this.used, this.large = false});

  final bool used;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final colors = conditionColors(used);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: large ? 12 : 9, vertical: large ? 5 : 3),
      decoration: BoxDecoration(
        color: Color.alphaBlend(colors.fill, AppColors.surface),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: colors.border),
      ),
      child: Text(
        conditionLabel(context, used),
        style: TextStyle(color: colors.text, fontSize: large ? 13 : 11, fontWeight: FontWeight.w800),
      ),
    );
  }
}

/// الكل / جديد / مستعمل، وكل واحد بعدده.
class ConditionFilterBar extends StatelessWidget {
  const ConditionFilterBar({super.key, required this.value, required this.onChanged, this.counts});

  final ConditionFilter value;
  final ValueChanged<ConditionFilter> onChanged;
  final SplitCount? counts;

  @override
  Widget build(BuildContext context) {
    final labels = {
      ConditionFilter.all: (tr(context, 'الكل', 'All'), counts?.all),
      ConditionFilter.fresh: (tr(context, 'جديد', 'New'), counts?.fresh),
      ConditionFilter.used: (tr(context, 'مستعمل', 'Used'), counts?.used),
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: AppColors.surfaceHighlight, borderRadius: BorderRadius.circular(14)),
      child: Row(
        children: [
          for (final entry in labels.entries)
            Expanded(
              child: _SegmentPill(
                label: entry.value.$1,
                count: entry.value.$2,
                selected: entry.key == value,
                onTap: () => onChanged(entry.key),
              ),
            ),
        ],
      ),
    );
  }
}

class _SegmentPill extends StatelessWidget {
  const _SegmentPill({required this.label, required this.count, required this.selected, required this.onTap});

  final String label;
  final int? count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.ink : AppColors.textSecondary;
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? AppColors.surface : Colors.transparent,
            borderRadius: BorderRadius.circular(11),
            boxShadow: selected
                ? [BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 6, offset: const Offset(0, 2))]
                : null,
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              children: [
                Text(label, style: TextStyle(color: color, fontSize: 13, fontWeight: FontWeight.w800)),
                if (count != null) ...[
                  const SizedBox(width: 5),
                  Text('$count', style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600)),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// بلاطة رقم فوق القايمة: الرقم، اسمه، وسطر تفصيل.
class ProductsStatTile extends StatelessWidget {
  const ProductsStatTile({
    super.key,
    required this.value,
    required this.label,
    this.detail = '',
    this.dark = false,
    this.valueColor,
    this.onTap,
  });

  final String value;
  final String label;
  final String detail;
  final bool dark;
  final Color? valueColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final muted = dark ? onDarkMuted : noteText;
    return OpsCard(
      margin: EdgeInsets.zero,
      dark: dark,
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11, height: 1.35, fontWeight: FontWeight.w600, color: muted),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 22,
                height: 1.2,
                fontWeight: FontWeight.w800,
                color: dark ? onDark : (valueColor ?? AppColors.ink),
              ),
            ),
          ),
          if (detail.isNotEmpty)
            Text(
              detail,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 10, height: 1.4, color: muted),
            ),
        ],
      ),
    );
  }
}

/// بلاطات متساوية في العرض والطول.
class ProductsStatsRow extends StatelessWidget {
  const ProductsStatsRow({super.key, required this.tiles});
  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < tiles.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(child: tiles[i]),
              ],
            ],
          ),
        ),
      );
}

String splitText(BuildContext context, SplitCount split) =>
    tr(context, '${split.fresh} جديد · ${split.used} مستعمل', '${split.fresh} new · ${split.used} used');

/// صورة المنتج وعليها عدد الصور.
class ProductThumb extends StatelessWidget {
  const ProductThumb({super.key, required this.url, this.size = 84, this.count = 0});

  final String url;
  final double size;
  final int count;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: SizedBox.square(
          dimension: size,
          child: Stack(
            fit: StackFit.expand,
            children: [
              ProductImage(url: url),
              if (count > 1)
                Positioned(
                  left: 5,
                  bottom: 5,
                  child: _PhotoTag(icon: Icons.photo_library_outlined, text: '$count'),
                ),
            ],
          ),
        ),
      );
}

class _PhotoTag extends StatelessWidget {
  const _PhotoTag({required this.text, this.icon});
  final String text;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.6), borderRadius: BorderRadius.circular(99)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[Icon(icon, size: 10, color: Colors.white), const SizedBox(width: 3)],
            Text(text, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700)),
          ],
        ),
      );
}

class ProductImage extends StatelessWidget {
  const ProductImage({super.key, required this.url, this.fit = BoxFit.cover});
  final String url;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final placeholder = ColoredBox(
      color: AppColors.surfaceLight,
      child: Center(child: Icon(Icons.image_outlined, color: faintText)),
    );
    if (!url.startsWith('http')) return placeholder;
    return Image.network(url, fit: fit, errorBuilder: (c, e, s) => placeholder);
  }
}

/// زرار جوه الكارت: النص بيصغر بدل ما يتقص على الشاشات الضيقة.
class ProductAction extends StatelessWidget {
  const ProductAction({
    super.key,
    required this.label,
    required this.onPressed,
    this.tone = OpsTone.neutral,
    this.solid = false,
    this.icon,
    this.busy = false,
    this.height = 42,
  });

  final String label;
  final VoidCallback? onPressed;
  final OpsTone tone;
  final bool solid;
  final IconData? icon;
  final bool busy;
  final double height;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, border) = _colors();
    return SizedBox(
      height: height,
      child: FilledButton(
        onPressed: busy ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: fg,
          disabledBackgroundColor: bg.withValues(alpha: 0.5),
          disabledForegroundColor: fg.withValues(alpha: 0.6),
          minimumSize: Size.zero,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: border)),
        ),
        child: busy
            ? SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2, color: fg))
            : FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  children: [
                    if (icon != null) ...[Icon(icon, size: 17), const SizedBox(width: 5)],
                    Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
                  ],
                ),
              ),
      ),
    );
  }

  (Color, Color, Color) _colors() {
    if (solid) {
      final fill = tone == OpsTone.danger ? AppColors.danger : AppColors.primaryDark;
      return (fill, Colors.white, fill);
    }
    return switch (tone) {
      OpsTone.success => (AppColors.successLight, AppColors.successDark, AppColors.successBorder),
      OpsTone.danger => (AppColors.dangerLight, AppColors.dangerDark, AppColors.dangerBorder),
      OpsTone.warning => (AppColors.warningLight, AppColors.warningDark, AppColors.warningBorder),
      _ => (AppColors.surface, AppColors.ink, AppColors.cardBorder),
    };
  }
}

/// الشريط الثابت تحت صفحات التفاصيل.
class ProductsBottomBar extends StatelessWidget {
  const ProductsBottomBar({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.cardBorder)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < children.length; i++) ...[if (i > 0) const SizedBox(height: 8), children[i]],
              ],
            ),
          ),
        ),
      );
}

/// صفحة تفاصيل: محتوى بيتسحب، وتحته شريط الأزرار.
class ProductsPage extends StatelessWidget {
  const ProductsPage({
    super.key,
    required this.title,
    this.subtitle,
    required this.body,
    this.actions = const [],
    this.bottom = const [],
  });

  final String title;
  final String? subtitle;
  final Widget body;
  final List<Widget> actions;
  final List<Widget> bottom;

  @override
  Widget build(BuildContext context) => OpsPage(
        title: title,
        subtitle: subtitle,
        actions: actions,
        body: bottom.isEmpty
            ? body
            : Column(children: [Expanded(child: body), ProductsBottomBar(children: bottom)]),
      );
}

const kProductsPagePadding = EdgeInsets.fromLTRB(14, 10, 14, 28);

/// شريط رفيع مقسوم أزرق (جديد) وبنفسجي (مستعمل).
class SplitBar extends StatelessWidget {
  const SplitBar({super.key, required this.split, this.height = 8, this.fraction = 1});

  final SplitCount split;
  final double height;

  /// طول الشريط بالنسبة لأكبر قيمة (في التقارير).
  final double fraction;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(height),
        child: Container(
          height: height,
          color: AppColors.surfaceHighlight,
          alignment: AlignmentDirectional.centerStart,
          child: split.all == 0
              ? null
              : FractionallySizedBox(
                  widthFactor: fraction.clamp(0.02, 1),
                  child: Row(
                    children: [
                      if (split.fresh > 0)
                        Expanded(flex: split.fresh, child: ColoredBox(color: conditionColors(false).bar, child: const SizedBox.expand())),
                      if (split.fresh > 0 && split.used > 0) ColoredBox(color: AppColors.surface, child: const SizedBox(width: 2)),
                      if (split.used > 0)
                        Expanded(flex: split.used, child: ColoredBox(color: conditionColors(true).bar, child: const SizedBox.expand())),
                    ],
                  ),
                ),
        ),
      );
}

class SplitLegend extends StatelessWidget {
  const SplitLegend({super.key});

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 14,
        children: [
          for (final used in const [false, true])
            Row(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(color: conditionColors(used).bar, borderRadius: BorderRadius.circular(3)),
              ),
              const SizedBox(width: 5),
              Text(conditionLabel(context, used), style: TextStyle(fontSize: 11, color: noteText)),
            ]),
        ],
      );
}

/// زرار «عرض المزيد» تحت القوايم اللي بصفحات.
class LoadMoreButton extends StatefulWidget {
  const LoadMoreButton({super.key, required this.loaded, required this.total, required this.onLoad});

  final int loaded;
  final int total;

  /// بيرجع رسالة الخطأ لو فيه.
  final Future<String?> Function() onLoad;

  @override
  State<LoadMoreButton> createState() => _LoadMoreButtonState();
}

class _LoadMoreButtonState extends State<LoadMoreButton> {
  bool _busy = false;

  Future<void> _load() async {
    setState(() => _busy = true);
    final error = await widget.onLoad();
    if (!mounted) return;
    setState(() => _busy = false);
    if (error != null) showProductsMessage(context, error, ok: false);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.loaded >= widget.total) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: OpsButton(
        kind: OpsButtonKind.outline,
        busy: _busy,
        onPressed: _load,
        label: tr(context, 'عرض المزيد (${widget.loaded} من ${widget.total})', 'Show more (${widget.loaded} of ${widget.total})'),
      ),
    );
  }
}

void showProductsMessage(BuildContext context, String text, {bool ok = true}) {
  ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text), backgroundColor: ok ? AppColors.successDark : AppColors.danger));
}

/// المشتري أو البائع: الاسم ورقمه، وأزرار الاتصال والمحادثة.
class PartyCard extends StatelessWidget {
  const PartyCard({super.key, required this.role, required this.person, this.onChat, this.chatLabel, this.onProfile});

  final String role;
  final ProductPerson person;
  final VoidCallback? onChat;
  final String? chatLabel;

  /// الأدمن بس: يفتح صفحة الشخص الكاملة (بياناته، إيميله، نشاطه، حساباته).
  final VoidCallback? onProfile;

  @override
  Widget build(BuildContext context) {
    final hasPhone = person.phone.isNotEmpty;
    return OpsCard(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              OpsAvatar(name: person.name, image: person.imageUrl, size: 42),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(role, style: TextStyle(fontSize: 11, color: noteText)),
                    Text(
                      person.name.isEmpty ? '—' : person.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.ink),
                    ),
                    _PersonFacts(person: person),
                  ],
                ),
              ),
            ],
          ),
          if (hasPhone || onChat != null) ...[
            const SizedBox(height: 10),
            OpsButtonRow(children: [
              if (hasPhone)
                ProductAction(
                  label: tr(context, 'اتصال', 'Call'),
                  icon: Icons.call_outlined,
                  onPressed: () => callPhone(context, person.phone),
                ),
              if (hasPhone)
                ProductAction(
                  label: tr(context, 'واتساب', 'WhatsApp'),
                  icon: Icons.chat_outlined,
                  tone: OpsTone.success,
                  onPressed: () => openWhatsApp(context, person.phone),
                ),
              if (onChat != null)
                ProductAction(
                  label: chatLabel ?? tr(context, 'محادثة', 'Chat'),
                  icon: Icons.forum_outlined,
                  onPressed: onChat,
                ),
            ]),
          ],
          if (onProfile != null) ...[
            const SizedBox(height: 8),
            ProductAction(
              label: tr(context, 'بياناته الكاملة', 'Full profile'),
              icon: Icons.badge_outlined,
              onPressed: onProfile,
            ),
          ],
        ],
      ),
    );
  }
}

class _PersonFacts extends StatelessWidget {
  const _PersonFacts({required this.person});
  final ProductPerson person;

  @override
  Widget build(BuildContext context) {
    final rated = person.rating > 0;
    if (!person.verified && !person.frozen && !rated) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Wrap(
        spacing: 6,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (person.verified) OpsBadge(tr(context, 'موثّق', 'Verified'), tone: OpsTone.success, icon: Icons.verified_outlined),
          if (person.frozen) OpsBadge(tr(context, 'حساب موقوف', 'Frozen'), tone: OpsTone.danger),
          if (rated)
            Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.star_rounded, size: 15, color: AppColors.warning),
              Text(person.rating.toStringAsFixed(1), style: TextStyle(fontSize: 11.5, color: noteText)),
            ]),
        ],
      ),
    );
  }
}

/// أرقام مصر بتتكتب 01… وواتساب محتاجها 201….
String whatsAppNumber(String phone) {
  final digits = phone.replaceAll(RegExp(r'\D'), '');
  if (digits.startsWith('00')) return digits.substring(2);
  return digits.startsWith('0') ? '2$digits' : digits;
}

Future<void> openWhatsApp(BuildContext context, String phone) =>
    _launch(context, Uri.https('wa.me', '/${whatsAppNumber(phone)}'));

Future<void> openMap(BuildContext context, double latitude, double longitude) => _launch(
      context,
      Uri.https('www.google.com', '/maps/search/', {'api': '1', 'query': '$latitude,$longitude'}),
    );

Future<void> _launch(BuildContext context, Uri uri) async {
  final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!ok && context.mounted) {
    showProductsMessage(context, tr(context, 'تعذر فتح التطبيق', 'Could not open the app'), ok: false);
  }
}

/// خط زمني: نقطة لكل خطوة، وآخر خطوة فوق.
class DecisionTimeline extends StatelessWidget {
  const DecisionTimeline({super.key, required this.entries});
  final List<DecisionEntry> entries;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          for (var i = 0; i < entries.length; i++)
            TimelineRow(
              last: i == entries.length - 1,
              color: i == 0 ? AppColors.info : AppColors.borderMedium,
              child: _entry(context, entries[i]),
            ),
        ],
      );

  Widget _entry(BuildContext context, DecisionEntry e) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(e.label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.ink)),
          if (e.note.isNotEmpty)
            Text(e.note, style: TextStyle(fontSize: 12.5, height: 1.6, color: noteText)),
          Text(
            [if (e.by.isNotEmpty) e.by, if (e.at != null) '${dateOf(e.at)} ${timeOf(e.at)}'].join(' · '),
            style: TextStyle(fontSize: 11, color: faintText),
          ),
        ],
      );
}

class TimelineRow extends StatelessWidget {
  const TimelineRow({super.key, required this.child, required this.last, required this.color});
  final Widget child;
  final bool last;
  final Color color;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 14,
              child: Column(
                children: [
                  const SizedBox(height: 6),
                  Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
                  if (!last) Expanded(child: Container(width: 2, color: AppColors.borderLight)),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(child: Padding(padding: const EdgeInsets.only(bottom: 14), child: child)),
          ],
        ),
      );
}

/// مربع معلومة (عنوان صغير وقيمة) في شبكة من عمودين.
class InfoGrid extends StatelessWidget {
  const InfoGrid({super.key, required this.items});
  final List<(String, String)> items;

  @override
  Widget build(BuildContext context) {
    final filled = items.where((i) => i.$2.trim().isNotEmpty).toList();
    return Column(
      children: [
        for (var i = 0; i < filled.length; i += 2)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _box(filled[i])),
                  if (i + 1 < filled.length) ...[const SizedBox(width: 8), Expanded(child: _box(filled[i + 1]))],
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _box((String, String) item) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(color: AppColors.surfaceLight, borderRadius: BorderRadius.circular(12)),
        child: OpsInfo(item.$1, item.$2),
      );
}

/// سطر الشارات فوق الكارت: الشارات يمين والوقت شمال، وبتنزل سطر لو المساحة ضاقت.
class CardTopLine extends StatelessWidget {
  const CardTopLine({super.key, required this.badges, this.trailing = ''});
  final List<Widget> badges;
  final String trailing;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Wrap(spacing: 6, runSpacing: 4, children: badges)),
          if (trailing.isNotEmpty) ...[
            const SizedBox(width: 6),
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(trailing, style: TextStyle(fontSize: 11, color: faintText)),
            ),
          ],
        ],
      );
}

TextStyle get cardTitleStyle => TextStyle(fontSize: 14, height: 1.4, fontWeight: FontWeight.w800, color: AppColors.ink);
TextStyle get cardMetaStyle => TextStyle(fontSize: 11.5, height: 1.5, color: noteText);
TextStyle get cardPriceStyle => TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: AppColors.ink);

String egp(BuildContext context, num value) {
  final text = value == value.roundToDouble() ? value.toStringAsFixed(0) : value.toStringAsFixed(2);
  final grouped = text.replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(\.|$))'), (m) => '${m[1]},');
  return tr(context, '$grouped ج.م', 'EGP $grouped');
}
