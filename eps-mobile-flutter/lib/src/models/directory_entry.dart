import 'json_utils.dart';

/// An office or hotline people can call (`GET /directory`).
class DirectoryEntry {
  const DirectoryEntry({
    required this.name,
    required this.category,
    required this.numbers,
    this.description,
    this.address,
  });

  final String name;

  /// emergency, police, fire, medical, disaster, utilities or office.
  final String category;

  /// The numbers as typed, several separated by "/".
  final String numbers;
  final String? description;
  final String? address;

  /// Each number on its own, as it is to be shown.
  List<String> get eachNumber => numbers
      .split('/')
      .map((n) => n.trim())
      .where((n) => n.isNotEmpty)
      .toList();

  /// What the dialer is given: the digits, and the leading + of an international number.
  static String dialable(String number) {
    final digits = number.replaceAll(RegExp(r'[^0-9]'), '');
    return number.trimLeft().startsWith('+') ? '+$digits' : digits;
  }

  factory DirectoryEntry.fromJson(Map<String, dynamic> json) => DirectoryEntry(
        name: asString(json['name']),
        category: asString(json['category'], fallback: 'office'),
        numbers: asString(json['numbers']),
        description: asStringOrNull(json['description']),
        address: asStringOrNull(json['address']),
      );
}
