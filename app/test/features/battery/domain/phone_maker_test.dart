import 'package:app/src/features/battery/domain/entities/phone_maker.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('maps Build.MANUFACTURER to the makers with an autostart step', () {
    expect(phoneMakerOf('Xiaomi'), PhoneMaker.xiaomi);
    expect(phoneMakerOf('Redmi'), PhoneMaker.xiaomi);
    expect(phoneMakerOf('POCO'), PhoneMaker.xiaomi);
    expect(phoneMakerOf('HUAWEI'), PhoneMaker.huawei);
    expect(phoneMakerOf('samsung'), PhoneMaker.samsung);
    expect(phoneMakerOf('OPPO'), PhoneMaker.oppo);
    expect(phoneMakerOf('vivo'), PhoneMaker.vivo);
  });

  test('other makers, empty or null: no maker step', () {
    expect(phoneMakerOf('Google'), isNull);
    expect(phoneMakerOf('OnePlus'), isNull);
    expect(phoneMakerOf(''), isNull);
    expect(phoneMakerOf(null), isNull);
  });
}
