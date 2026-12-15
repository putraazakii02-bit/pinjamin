String formatDailyPrice(String value) {
  final match = RegExp(r'^([0-9]+)(?:\.([0-9]+))?$').firstMatch(value);
  if (match == null) return value;

  var integerPart = match.group(1)!;
  while (integerPart.length > 1 && integerPart.startsWith('0')) {
    integerPart = integerPart.substring(1);
  }

  final groupedInteger = StringBuffer();
  for (var index = 0; index < integerPart.length; index++) {
    groupedInteger.write(integerPart[index]);
    final remainingDigits = integerPart.length - index - 1;
    if (remainingDigits > 0 && remainingDigits % 3 == 0) {
      groupedInteger.write('.');
    }
  }

  final fraction = match.group(2) ?? '';
  final displayedFraction = RegExp(r'[1-9]').hasMatch(fraction) ? fraction : '';
  return 'Rp $groupedInteger${displayedFraction.isEmpty ? '' : ',$displayedFraction'}';
}
