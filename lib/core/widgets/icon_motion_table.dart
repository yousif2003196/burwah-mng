import 'package:flutter/material.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';

/// The best motion for each icon; anything not listed gets [IconMotion.pop].
IconMotion motionFor(IconData icon) =>
    _motionByCode[icon.codePoint] ?? IconMotion.pop;

final Map<int, IconMotion> _motionByCode = _buildMotionTable();

Map<int, IconMotion> _buildMotionTable() {
  final table = <int, IconMotion>{};
  void put(IconMotion motion, List<IconData> icons) {
    for (final icon in icons) {
      table[icon.codePoint] = motion;
    }
  }

  put(IconMotion.none, [
    Icons.circle,
    Icons.arrow_forward_ios,
    Icons.arrow_back_ios,
    Icons.arrow_back_ios_new_rounded,
    Icons.arrow_back,
    Icons.arrow_forward,
    Icons.chevron_left_rounded,
    Icons.close,
    Icons.close_rounded,
    Icons.radio_button_unchecked,
    Icons.radio_button_checked,
    Icons.add,
    Icons.list,
    Icons.sort,
    Icons.remove_circle_outline,
    Icons.arrow_circle_left_outlined,
    // The bank icon is replaced by a ready-made animation (MoneyBagIcon), so it
    // needs no motion here.
    Icons.account_balance,
    Icons.account_balance_outlined,
  ]);
  put(IconMotion.tick, [
    Icons.check,
    Icons.check_circle,
    Icons.check_circle_outline,
    Icons.check_circle_rounded,
    Icons.verified,
    Icons.verified_outlined,
    Icons.verified_user,
    Icons.verified_user_outlined,
    Icons.checklist,
    Icons.domain_verification,
    Icons.fact_check_outlined,
  ]);
  put(IconMotion.tilt, [
    Icons.account_balance_wallet,
    Icons.account_balance_wallet_outlined,
    Icons.credit_card,
    Icons.credit_card_outlined,
    Icons.add_card_outlined,
    Icons.savings_rounded,
    Icons.payments_outlined,
    Icons.balance_outlined,
  ]);
  put(IconMotion.flip, [
    Icons.monetization_on_rounded,
    Icons.percent,
    Icons.percent_rounded,
  ]);
  put(IconMotion.rise, [
    Icons.trending_up,
    Icons.trending_up_rounded,
    Icons.bar_chart_rounded,
    Icons.bar_chart_outlined,
    Icons.auto_graph,
    Icons.table_chart,
    Icons.dashboard_rounded,
  ]);
  put(IconMotion.shake, [
    Icons.warning_amber,
    Icons.warning_amber_rounded,
    Icons.lock_outline,
    Icons.lock_outline_rounded,
    Icons.block,
    Icons.block_outlined,
    Icons.cancel_outlined,
    Icons.highlight_off,
    Icons.do_not_disturb_alt,
    Icons.cloud_off_outlined,
    Icons.assignment_late_outlined,
  ]);
  put(IconMotion.strike, [Icons.gavel, Icons.gavel_rounded]);
  put(IconMotion.nudgeUp, [
    Icons.lock_open,
    Icons.arrow_upward,
    Icons.ios_share,
    Icons.share_outlined,
  ]);
  put(IconMotion.nudgeDown, [
    Icons.download_rounded,
    Icons.arrow_downward,
    Icons.call_received,
    Icons.south_west,
    Icons.file_download_outlined,
    Icons.archive_outlined,
  ]);
  put(IconMotion.nudgeRight, [
    Icons.send_outlined,
    Icons.north_east,
    Icons.call_made,
    Icons.logout_rounded,
    Icons.local_shipping,
    Icons.local_shipping_outlined,
    Icons.swap_horiz_rounded,
    Icons.compare_arrows_rounded,
  ]);
  put(IconMotion.spin, [
    Icons.refresh,
    Icons.sync,
    Icons.sync_alt,
    Icons.schedule,
    Icons.access_time,
    Icons.pie_chart_outline,
  ]);
  put(IconMotion.spinBack, [
    Icons.restore_outlined,
    Icons.history,
    Icons.history_rounded,
    Icons.undo,
    Icons.undo_rounded,
  ]);
  put(IconMotion.turn, [Icons.hourglass_top_rounded, Icons.hourglass_empty]);
  put(IconMotion.ring, [
    Icons.notifications_none_rounded,
    Icons.notifications_none_outlined,
    Icons.campaign,
    Icons.campaign_outlined,
  ]);
  put(IconMotion.wiggle, [
    Icons.edit,
    Icons.edit_outlined,
    Icons.edit_note,
    Icons.edit_document,
    Icons.edit_calendar,
    Icons.drive_file_rename_outline,
    Icons.build,
    Icons.build_circle,
    Icons.build_circle_outlined,
    Icons.handyman_outlined,
    Icons.home_repair_service_outlined,
    Icons.tune,
    Icons.tune_rounded,
    Icons.handshake,
    Icons.handshake_outlined,
    Icons.attach_file,
  ]);
  put(IconMotion.flash, [Icons.bolt, Icons.bolt_rounded, Icons.flash_on]);
  put(IconMotion.pulse, [
    Icons.pause_circle_outline,
    Icons.pending_actions,
    Icons.pending_actions_outlined,
    Icons.fingerprint,
    Icons.fingerprint_rounded,
    Icons.info_outline,
  ]);
  put(IconMotion.blink, [
    Icons.remove_red_eye_outlined,
    Icons.visibility_outlined,
  ]);
  put(IconMotion.orbit, [
    Icons.search,
    Icons.search_rounded,
    Icons.search_off,
    Icons.search_off_rounded,
    Icons.manage_search,
  ]);
  return table;
}
