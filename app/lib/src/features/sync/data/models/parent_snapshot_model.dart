import '../../../../core/error/exceptions.dart';
import '../../../medicines/data/models/medicine_model.dart';
import '../../domain/entities/parent_snapshot.dart';

abstract final class ParentSnapshotModel {
  static ParentSnapshot fromJson(Object? json) {
    if (json is! Map) throw const ParsingException('snapshot is not an object');
    final id = json['id'];
    final name = json['display_name'];
    final timezone = json['timezone'];
    final version = json['sync_version'];
    final medicines = json['medicines'];
    if (id is! String ||
        name is! String ||
        timezone is! String ||
        version is! int ||
        medicines is! List) {
      throw const ParsingException('unexpected snapshot shape');
    }
    return ParentSnapshot(
      profileId: id,
      displayName: name,
      timezone: timezone,
      version: version,
      medicines: List.unmodifiable(
        medicines.map((m) => MedicineModel.fromJson(m, profileId: id)),
      ),
    );
  }
}
