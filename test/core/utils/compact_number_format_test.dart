import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:roy_casual_kit/core/utils/format.dart';

void main() {
  setUp(() {
    final old = Get.locale;
    Get.locale = const Locale('en');
    addTearDown(() => Get.locale = old);
  });

  test('bảng chuẩn theo dữ liệu locale của intl', () {
    for (final (locale, thousand, million) in [
      ('en', '1.5K', '12.3M'),
      ('vi', '1,5 N', '12,3 Tr'),
      ('es', '1,5 mil', '12,3 M'),
      ('pt', '1,5 mil', '12,3 mi'),
      ('id', '1,5 rb', '12,3 jt'),
      ('th', '1.5K', '12.3M'),
      ('ja', '1500', '1234.6万'),
    ]) {
      expect(fmtNumCompact(1500, locale: locale), thousand, reason: locale);
      expect(fmtNumCompact(12345678, locale: locale), million, reason: locale);
    }
  });

  test('locale mặc định lấy từ Get, tham số ghi đè rõ ràng', () {
    Get.locale = const Locale('vi');
    expect(fmtNumCompact(1500), '1,5 N');
    expect(fmtNumCompact(1500, locale: 'en'), '1.5K');
    Get.locale = const Locale('ja');
    expect(fmtNumCompact(10000), '1万');
    Get.locale = null;
    expect(fmtNumCompact(1500), '1.5K');
  });

  test('số nhỏ giữ phần thập phân thay vì bị cắt về số nguyên', () {
    expect(fmtNumCompact(0), '0');
    expect(fmtNumCompact(999), '999');
    expect(fmtNumCompact(12.56), '12.6');
    expect(fmtNumCompact(-12.56), '-12.6');
    expect(fmtNumCompact(0.125, precision: 2), '0.13');
  });

  test('giới hạn thập phân 0..2 và không ép số 0 thừa', () {
    expect(fmtNumCompact(1234, precision: 0), '1K');
    expect(fmtNumCompact(1234, precision: 1), '1.2K');
    expect(fmtNumCompact(1234, precision: 2), '1.23K');
    expect(fmtNumCompact(1000, precision: 2), '1K');
    expect(fmtNumCompact(12345678, precision: 2), '12.35M');
  });

  test('làm tròn qua ranh giới sẽ đổi đơn vị', () {
    expect(fmtNumCompact(999949), '999.9K');
    expect(fmtNumCompact(999950), '1M');
    expect(fmtNumCompact(-999950), '-1M');
    expect(fmtNumCompact(999.95), '1K');
    expect(fmtNumCompact(999999999), '1B');
  });

  test('locale không được hỗ trợ dùng số đầy đủ, không bịa hậu tố', () {
    expect(fmtNumCompact(1234567, locale: 'xx_XX'), '1,234,567');
    expect(fmtNumCompact(-1234.56, locale: 'xx_XX'), '-1,234.6');
    expect(fmtNumCompact(1234.567, locale: 'xx_XX', precision: 2), '1,234.57');
  });

  test('locale vùng được tôn trọng và kiểu không rút gọn dùng mẫu bản địa', () {
    expect(fmtNumCompact(1500, locale: 'pt_BR'), '1,5 mil');
    expect(fmtNumCompact(1500, locale: 'de'), '1500');
    expect(fmtNumCompact(1000000, locale: 'de'), '1 Mio.');
  });

  test('giá trị lớn nhưng dưới 2^63 vẫn có kết quả', () {
    expect(fmtNumCompact(1e18), '1000000T');
    expect(fmtNumCompact(1e18, locale: 'ja'), '100京');
    expect(fmtNumCompact(9223372036854775807), isNotEmpty);
    expect(fmtNumCompact(-9223372036854775807), isNotEmpty);
    expect(fmtNumCompact(9223372036854774784.0), isNotEmpty);
  });

  test('từ 2^63 trở lên bị từ chối thay vì trả kết quả sai', () {
    for (final value in [
      9223372036854775808.0,
      -9223372036854775808.0,
      1e100,
      1e308,
      -1e308,
    ]) {
      expect(() => fmtNumCompact(value), throwsArgumentError, reason: '$value');
    }
  });

  test('NaN và hai vô cực đều bị từ chối bằng ArgumentError riêng', () {
    for (final value in [
      double.nan,
      double.infinity,
      double.negativeInfinity,
    ]) {
      expect(
        () => fmtNumCompact(value),
        throwsA(
          isA<ArgumentError>()
              .having((e) => e.name, 'name', 'n')
              .having((e) => e.message, 'message', contains('hữu hạn')),
        ),
        reason: '$value',
      );
    }
  });

  test('đầu vào sai là ArgumentError, không để lỗi nội bộ intl thoát ra', () {
    for (final value in [
      double.nan,
      double.infinity,
      double.negativeInfinity,
    ]) {
      expect(() => fmtNumCompact(value), throwsArgumentError);
    }
    for (final precision in [-1, 3, 1000000]) {
      expect(
        () => fmtNumCompact(1234, precision: precision),
        throwsArgumentError,
      );
    }
  });

  test('fmtNum không thay đổi', () {
    Get.locale = const Locale('vi');
    expect(fmtNum(1234567), '1.234.567');
    Get.locale = const Locale('en');
    expect(fmtNum(1234567), '1,234,567');
  });
}
