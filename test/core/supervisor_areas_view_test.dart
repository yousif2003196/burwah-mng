import 'package:flutter_test/flutter_test.dart';

import 'package:barwah_app/core/widgets/supervisor_areas_view.dart';

void main() {
  test('parses whole governorates and governorates with cities', () {
    final groups = parseSupervisorAreas('كل مدن الجيزة · البحيرة: دمنهور، رشيد');
    expect(groups.map((g) => g.governorate), ['الجيزة', 'البحيرة']);
    expect(groups[0].allCities, isTrue);
    expect(groups[1].cities, ['دمنهور', 'رشيد']);
  });

  test('short text lists up to three governorates', () {
    expect(supervisorAreasShort('كل مدن البحيرة · كل مدن القاهرة'), 'البحيرة · القاهرة');
    expect(supervisorAreasShort(''), '');
  });

  test('short text marks a wide scope over three governorates', () {
    expect(
      supervisorAreasShort('كل مدن البحيرة · كل مدن القاهرة · كل مدن الجيزة · أسوان: إدفو · كل مدن قنا'),
      'البحيرة · القاهرة · نطاق واسع +3',
    );
  });

  test('every governorate in full is nationwide', () {
    final text = List.generate(egyptGovernoratesCount, (i) => 'كل مدن محافظة $i').join(' · ');
    expect(supervisorAreasShort(text), 'كل الجمهورية');
  });
}
