import 'package:icue_ui/icue_ui.dart';

/// Task dates as shown on screen; timestamps are shown in India time.
extension FacilityDates on DateTime? {
  String formattedFullDate({String fallback = '-'}) =>
      this?.toDisplayDate() ?? fallback;

  String formattedTime() => this?.toIndianTime().toTime12() ?? '-';

  String formattedFullDateTime() =>
      this?.toIndianTime().toDisplayDateTime() ?? '-';
}
