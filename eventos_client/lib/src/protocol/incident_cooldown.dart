/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
/*   To generate run: "serverpod generate"    */

// ignore_for_file: implementation_imports
// ignore_for_file: library_private_types_in_public_api
// ignore_for_file: non_constant_identifier_names
// ignore_for_file: public_member_api_docs
// ignore_for_file: type_literal_in_constant_pattern
// ignore_for_file: use_super_parameters
// ignore_for_file: invalid_use_of_internal_member

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'package:serverpod_client/serverpod_client.dart' as _isc;

abstract class IncidentCooldown
    implements
        _isc.SerializableException,
        _isc.SerializableModel,
        _isc.ProtocolSerialization {
  IncidentCooldown._({required this.remainingSeconds});

  factory IncidentCooldown({required int remainingSeconds}) =
      _IncidentCooldownImpl;

  factory IncidentCooldown.fromJson(Map<String, dynamic> jsonSerialization) {
    return IncidentCooldown(
      remainingSeconds: jsonSerialization['remainingSeconds'] as int,
    );
  }

  int remainingSeconds;

  /// Returns a shallow copy of this [IncidentCooldown]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  IncidentCooldown copyWith({int? remainingSeconds});
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'IncidentCooldown',
      'remainingSeconds': remainingSeconds,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'IncidentCooldown',
      'remainingSeconds': remainingSeconds,
    };
  }

  @override
  String toString() {
    return 'IncidentCooldown(remainingSeconds: $remainingSeconds)';
  }
}

class _IncidentCooldownImpl extends IncidentCooldown {
  _IncidentCooldownImpl({required int remainingSeconds})
    : super._(remainingSeconds: remainingSeconds);

  /// Returns a shallow copy of this [IncidentCooldown]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  IncidentCooldown copyWith({int? remainingSeconds}) {
    return IncidentCooldown(
      remainingSeconds: remainingSeconds ?? this.remainingSeconds,
    );
  }
}
