import 'package:flutter_test/flutter_test.dart';
import 'package:kosh_vio/features/sales/domain/entities/sale_entity.dart';
import 'package:kosh_vio/features/sales/presentation/services/sale_invoice_pdf.dart';
import 'package:kosh_vio/features/shop/domain/entities/shop_entity.dart';
import 'package:pdf/pdf.dart';

void main() {
  test('generates a printable PDF invoice', () async {
    final bytes = await SaleInvoicePdf.build(
      format: PdfPageFormat.a4,
      shop: ShopEntity(
        id: 'shop',
        businessId: 'business',
        name: 'Koshvio Store',
        category: 'Retail',
        shopType: 'Public',
        address: 'Kathmandu',
        phone: '9841414141',
        registrationNumber: 'REG-001',
        userId: 'owner',
        createdAt: DateTime(2026),
      ),
      sale: SaleEntity(
        id: 'sale',
        saleNumber: 'SALE-001',
        businessId: 'business',
        shopId: 'shop',
        items: const [
          SaleItemEntity(
            productId: 'product',
            productName: 'Test Product',
            sku: 'SKU-001',
            quantity: 2,
            unitSellingPrice: 100,
            unitCost: 60,
            grossSales: 200,
            discount: 0,
            netSales: 200,
            costOfGoodsSold: 120,
            grossProfit: 80,
          ),
        ],
        subtotal: 200,
        discount: 0,
        netSales: 200,
        tax: 0,
        totalAmount: 200,
        costOfGoodsSold: 120,
        grossProfit: 80,
        paidAmount: 200,
        balanceDue: 0,
        paymentMethod: 'cash',
        paymentStatus: 'paid',
        status: 'completed',
        customerName: 'Test Customer',
        createdBy: 'owner',
        createdAt: DateTime(2026, 7, 5, 10, 30),
      ),
    );

    expect(bytes.length, greaterThan(1000));
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    final pdfText = String.fromCharCodes(bytes);
    expect(pdfText, contains('Tax Invoice SALE-001'));
    expect(pdfText, contains('Koshvio Store'));
  });
}
