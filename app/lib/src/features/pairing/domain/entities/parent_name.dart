enum ParentNameError { required, tooLong }

abstract final class ParentNameRule {
  static const int maxLength = 50;

  static ParentNameError? validate(String name) {
    if (name.isEmpty) return ParentNameError.required;
    if (name.runes.length > maxLength) return ParentNameError.tooLong;
    return null;
  }
}
