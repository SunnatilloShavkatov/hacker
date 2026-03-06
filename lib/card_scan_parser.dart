class CardScanResult {
  const CardScanResult({required this.rawText, this.cardNumber, this.expiryDate});

  final String rawText;
  final String? cardNumber;
  final String? expiryDate;

  bool get hasMatch => cardNumber != null || expiryDate != null;
}

CardScanResult extractCardScanResult(String rawText) {
  final normalizedText = _normalizeNumericOcr(rawText);

  return CardScanResult(
    rawText: rawText.trim(),
    cardNumber: _extractCardNumber(normalizedText),
    expiryDate: _extractExpiryDate(normalizedText),
  );
}

String? _extractCardNumber(String text) {
  final lines = text.split(RegExp(r'[\r\n]+')).map((line) => line.trim()).where((line) => line.isNotEmpty).toList();
  final sources = <String>{};

  for (var index = 0; index < lines.length; index += 1) {
    final currentLine = lines[index];
    if (_digitLikeCount(currentLine) >= 13) {
      sources.add(currentLine);
    }

    if (index == lines.length - 1) {
      continue;
    }

    final combinedLine = '${lines[index]} ${lines[index + 1]}';
    if (_digitLikeCount(combinedLine) >= 13) {
      sources.add(combinedLine);
    }
  }

  for (final source in sources) {
    for (final match in _cardNumberPattern.allMatches(source)) {
      final digits = match.group(0)!.replaceAll(RegExp(r'\D'), '');
      if (digits.length < 13 || digits.length > 19) {
        continue;
      }

      if (_passesLuhn(digits)) {
        return digits;
      }
    }
  }

  return null;
}

int _digitLikeCount(String value) => _digitLikePattern.allMatches(value).length;

String? _extractExpiryDate(String text) {
  final sources = <String>{
    text,
    ...text.split(RegExp(r'[\r\n]+')).map((line) => line.trim()).where((line) => line.isNotEmpty),
  };

  for (final source in sources) {
    for (final match in _expiryPattern.allMatches(source)) {
      final month = match.group(1)!;
      final rawYear = match.group(2)!;
      final year = rawYear.length == 4 ? rawYear.substring(2) : rawYear;
      return '$month/$year';
    }
  }

  return null;
}

String _normalizeNumericOcr(String text) {
  final uppercaseText = text.toUpperCase();
  final buffer = StringBuffer();

  for (var index = 0; index < uppercaseText.length; index += 1) {
    final token = uppercaseText[index];
    final replacement = _lookalikeDigitMap[token];
    if (replacement == null) {
      buffer.write(token);
      continue;
    }

    final previous = index > 0 ? uppercaseText[index - 1] : '';
    final next = index + 1 < uppercaseText.length ? uppercaseText[index + 1] : '';
    final hasDigitNeighbor = _isDigit(previous) || _isDigit(next);

    buffer.write(hasDigitNeighbor ? replacement : token);
  }

  return buffer.toString();
}

bool _passesLuhn(String digits) {
  var sum = 0;
  var shouldDouble = false;

  for (var index = digits.length - 1; index >= 0; index -= 1) {
    var digit = int.parse(digits[index]);
    if (shouldDouble) {
      digit *= 2;
      if (digit > 9) {
        digit -= 9;
      }
    }

    sum += digit;
    shouldDouble = !shouldDouble;
  }

  return sum % 10 == 0;
}

final RegExp _cardNumberPattern = RegExp(r'(?<!\d)(?:\d[\s-]*){13,19}(?!\d)');
final RegExp _expiryPattern = RegExp(r'(?<!\d)(0[1-9]|1[0-2])\s*[/\-]\s*(\d{2}|\d{4})(?!\d)');
final RegExp _digitLikePattern = RegExp(r'[\dOQDIL|SB]');

const Map<String, String> _lookalikeDigitMap = <String, String>{
  'O': '0',
  'Q': '0',
  'D': '0',
  'I': '1',
  'L': '1',
  '|': '1',
  'S': '5',
  'B': '8',
};

bool _isDigit(String value) => value.isNotEmpty && value.codeUnitAt(0) >= 48 && value.codeUnitAt(0) <= 57;
