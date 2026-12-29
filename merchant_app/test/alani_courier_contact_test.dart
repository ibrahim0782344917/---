import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shitreed_merchant/delivery/alani_courier_contact.dart';
void main(){
  test('contact is normalized without accepting URI injection',(){
    expect(alAniIraqiContact('0770 123 4567'),'9647701234567');
    expect(alAniIraqiContact('+9647701234567'),'9647701234567');
    expect(alAniIraqiContact('009647701234567'),'9647701234567');
    expect(alAniIraqiContact('07701234567?x=1'),isNull);
    expect(alAniIraqiContact(''),isNull);
    expect(alAniIraqiContact('+12345678900'),isNull);
  });
  test('feature is closed in default build',()=>expect(AlAniCourierContact.enabled,isFalse));
  testWidgets('phone hidden on auth change',(tester)async{
    final changes=StreamController<void>.broadcast();
    var valid=true;
    await tester.pumpWidget(MaterialApp(home:AlAniContactNumberDialog(number:'9647700000000',sessionValid:()=>valid,reauthorize:()async=>true,authChanges:changes.stream)));
    expect(find.text('+9647700000000'),findsOneWidget);
    valid=false;changes.add(null);
    await tester.pump();
    expect(find.text('+9647700000000'),findsNothing);
    await tester.pumpWidget(const SizedBox());
    await changes.close();
  });
  testWidgets('phone hidden on server denial',(tester)async{
    await tester.pumpWidget(MaterialApp(home:AlAniContactNumberDialog(number:'9647700000000',sessionValid:()=>true,reauthorize:()async=>false,authChanges:const Stream<dynamic>.empty())));
    expect(find.text('+9647700000000'),findsOneWidget);
    await tester.pump(const Duration(seconds:3));await tester.pump();
    expect(find.text('+9647700000000'),findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('phone expires after ten seconds',(tester)async{
    await tester.pumpWidget(MaterialApp(home:AlAniContactNumberDialog(number:'9647700000000',sessionValid:()=>true,reauthorize:()async=>true,authChanges:const Stream<dynamic>.empty())));
    await tester.pump(const Duration(seconds:10));await tester.pump();
    expect(find.text('+9647700000000'),findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
