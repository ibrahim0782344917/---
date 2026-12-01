import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shitreed_admin/admin_pro_features.dart';

void main() {
  testWidgets('refresh reads new status and never presents stale status as current after failure', (tester) async {
    var status = 'accepted';
    var fail = false;
    var calls = 0;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: AdminOrderDetailPanel(
      orderId: 'fixture-order',
      loader: (_) async {
        calls++;
        if (fail) throw StateError('offline');
        return {'order': {'status': status, 'total_iqd': 40000, 'delivery_fee_iqd': 5000},
          'items': <dynamic>[], 'history': <dynamic>[]};
      },
    ))));
    await tester.pumpAndSettle();
    expect(find.text('الحالة: قبله المتجر'), findsOneWidget);
    status = 'ready';
    await tester.tap(find.byTooltip('تحديث حالة الطلب'));
    await tester.pumpAndSettle();
    expect(find.text('الحالة: جاهز للتسليم'), findsOneWidget);
    expect(find.text('رسوم التوصيل: 5000 د.ع'), findsOneWidget);
    fail = true;
    await tester.tap(find.byTooltip('تحديث حالة الطلب'));
    await tester.pumpAndSettle();
    expect(find.text('الحالة: جاهز للتسليم'), findsNothing);
    expect(find.textContaining('تعذر التحقق من الحالة الحالية'), findsOneWidget);
    expect(calls, 3);
  });
}
