import 'package:intl/intl.dart';

/// "Rp 39.000" — Indonesian thousands separators.
String formatIdr(int amount) {
  final digits = amount.toString().replaceAllMapped(
    RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
    (m) => '${m[1]}.',
  );
  return 'Rp $digits';
}

/// The price to show the user: what Google Play actually charges (tax
/// included, e.g. Rp 4.999) once the backend has synced it, otherwise the
/// backoffice price. Purchases are paid through Google Play, so showing the
/// backoffice price (e.g. Rp 5.000) would differ from the checkout sheet.
int displayPriceIdr(int priceIdr, int? playPriceGrossIdr) =>
    playPriceGrossIdr != null && playPriceGrossIdr > 0
    ? playPriceGrossIdr
    : priceIdr;

/// "31 Okt" — short promo end date, e.g. "Promo s/d 31 Okt".
String formatShortDate(DateTime date) =>
    DateFormat('d MMM', 'id_ID').format(date.toLocal());

/// "31 Okt 2026" — subscription start/end dates.
String formatLongDate(DateTime date) =>
    DateFormat('d MMM yyyy', 'id_ID').format(date.toLocal());

/// Parses an optional ISO-8601 timestamp from JSON.
DateTime? parseOptionalDate(Object? value) =>
    value is String ? DateTime.tryParse(value) : null;
