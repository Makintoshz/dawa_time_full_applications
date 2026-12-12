enum FoodRelation {
  before('before'),
  after('after'),
  any('any');

  const FoodRelation(this.apiValue);

  final String apiValue;

  static FoodRelation fromApi(Object? value) => FoodRelation.values.firstWhere(
    (relation) => relation.apiValue == value,
    orElse: () => FoodRelation.any,
  );
}
