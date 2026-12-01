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
}
