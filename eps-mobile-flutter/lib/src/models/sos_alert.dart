import 'dart:ui';

import 'json_utils.dart';

/// A kind of help an SOS can ask for. The list is managed by the city (`/sos/categories`).
class SosKind {
  const SosKind({
    required this.code,
    required this.label,
    required this.icon,
    required this.color,
  });

  factory SosKind.fromJson(Map<String, dynamic> json) {
    final hex = int.tryParse(
      asString(json['color']).replaceFirst('#', ''),
      radix: 16,
    );
    return SosKind(
      code: asString(json['code']),
      label: asString(json['label']),
      icon: asString(json['icon'], fallback: 'other'),
      color: Color(0xFF000000 | (hex ?? 0x4C5C79)),
    );
  }

  /// What the server keeps for an alert.
  final String code;
  final String label;

  /// The name of its sign (see `sosIcon`).
  final String icon;
  final Color color;
}

/// Shown until the server's list arrives, so an SOS never waits for it.
const builtInSosKinds = [
  SosKind(
    code: 'police',
    label: 'Police',
    icon: 'shield',
    color: Color(0xFF2A78D6),
  ),
  SosKind(code: 'fire', label: 'Fire', icon: 'fire', color: Color(0xFFEB6834)),
  SosKind(
    code: 'medical',
    label: 'Medical',
    icon: 'medical',
    color: Color(0xFFB3124B),
  ),
  SosKind(
    code: 'disaster',
    label: 'Rescue',
    icon: 'rescue',
    color: Color(0xFF1BA67A),
  ),
  SosKind(
    code: 'other',
    label: 'Other',
    icon: 'other',
    color: Color(0xFF7B57C2),
  ),
];

/// The citizen's own SOS (`/sos`): open until a dispatcher answers it, then closed or cancelled.
class SosAlert {
  const SosAlert({
    required this.id,
    required this.status,
    this.category,
    this.kind,
    this.createdAt,
    this.acknowledgedAt,
    this.closedAt,
    this.locatedAt,
  });

  factory SosAlert.fromJson(Map<String, dynamic> json) => SosAlert(
        id: asInt(json['id']),
        status: asString(json['status'], fallback: 'open'),
        category: json['category'] as String?,
        kind:
            json['kind'] == null ? null : SosKind.fromJson(asMap(json['kind'])),
        createdAt: asDate(json['createdAt']),
        acknowledgedAt: asDate(json['acknowledgedAt']),
        closedAt: asDate(json['closedAt']),
        locatedAt: asDate(json['locatedAt']),
      );

  final int id;

  /// open, acknowledged, resolved or cancelled.
  final String status;
  final DateTime? createdAt;
  final DateTime? acknowledgedAt;
  final DateTime? closedAt;

  /// The code of the kind of help asked for; null when not said.
  final String? category;

  /// That kind's name and look, also when it has since been renamed or switched off.
  final SosKind? kind;

  /// When the server last received a position; null while it has none.
  final DateTime? locatedAt;

  /// Somebody is still waiting for help: the phone keeps sending its position.
  bool get isActive => status == 'open' || status == 'acknowledged';
}

/// Where the phone is.
class SosPlace {
  const SosPlace({
    required this.latitude,
    required this.longitude,
    required this.at,
    this.accuracy,
  });

  final double latitude;
  final double longitude;

  /// In metres.
  final double? accuracy;
  final DateTime at;

  Map<String, dynamic> toJson() => {
        'latitude': latitude,
        'longitude': longitude,
        if (accuracy != null) 'accuracy': accuracy,
      };
}
