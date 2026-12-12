import 'package:equatable/equatable.dart';

import '../../domain/entities/medicine.dart';

sealed class MedicineFormResult extends Equatable {
  const MedicineFormResult();

  @override
  List<Object?> get props => const [];
}

final class MedicineFormSaved extends MedicineFormResult {
  const MedicineFormSaved(this.medicine);

  final Medicine medicine;

  @override
  List<Object?> get props => [medicine];
}

final class MedicineFormDeleted extends MedicineFormResult {
  const MedicineFormDeleted();
}

final class MedicineFormLinkLost extends MedicineFormResult {
  const MedicineFormLinkLost();
}
