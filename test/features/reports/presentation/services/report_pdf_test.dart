import 'package:flutter_test/flutter_test.dart';
import 'package:kosh_vio/features/reports/domain/report_analytics.dart';
import 'package:kosh_vio/features/reports/presentation/services/report_pdf.dart';
import 'package:kosh_vio/features/shop/domain/entities/shop_entity.dart';
import 'package:pdf/pdf.dart';

void main() {
  test('generates a formal report for an empty period', () async {
    final analytics = ReportAnalytics.build(
      sales: const [],
      products: const [],
      range: ReportRange(
        start: DateTime(2026, 7, 1),
        endExclusive: DateTime(2026, 8, 1),
      ),
    );

    final bytes = await ReportPdf.build(
      format: PdfPageFormat.a4,
      shop: ShopEntity(
        id: 'shop',
        name: 'Koshvio Store',
        category: 'Retail',
        shopType: 'Public',
        address: 'Kathmandu',
        phone: '9841414141',
        registrationNumber: 'REG-001',
        panVatNumber: '123456789',
        userId: 'owner',
        createdAt: DateTime(2026),
      ),
      analytics: analytics,
      periodLabel: 'July 2026',
    );

    expect(bytes.length, greaterThan(1000));
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    expect(String.fromCharCodes(bytes), contains('performance report'));
  });
}
