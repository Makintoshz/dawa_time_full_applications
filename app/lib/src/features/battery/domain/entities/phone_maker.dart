enum PhoneMaker { xiaomi, huawei, samsung, oppo, vivo }

PhoneMaker? phoneMakerOf(String? manufacturer) {
  final value = manufacturer?.toLowerCase().trim() ?? '';
  if (value.isEmpty) return null;
  if (value.contains('xiaomi') ||
      value.contains('redmi') ||
      value.contains('poco')) {
    return PhoneMaker.xiaomi;
  }
  if (value.contains('huawei')) return PhoneMaker.huawei;
  if (value.contains('samsung')) return PhoneMaker.samsung;
  if (value.contains('oppo')) return PhoneMaker.oppo;
  if (value.contains('vivo')) return PhoneMaker.vivo;
  return null;
}
