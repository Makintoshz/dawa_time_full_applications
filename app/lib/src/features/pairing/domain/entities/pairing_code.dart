import 'package:equatable/equatable.dart';

final class PairingCode extends Equatable {
  const PairingCode({
    required this.id,
    required this.code,
    required this.shortCode,
    required this.expiresAt,
  });

  final String id;
  final String code;
  final String shortCode;
  final DateTime expiresAt;

  String get qrData => '$qrPrefix$code';

  static const String qrPrefix = 'dawatime:pair:';

  static final RegExp shortCodeShape = RegExp(r'^\d{8}$');

  @override
  List<Object?> get props => [id, code, shortCode, expiresAt];

  @override
  String toString() => 'PairingCode($id)';
}
