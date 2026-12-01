import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

/// Never place the phone in the task list, logs, preferences or a persistent cache.
String? alAniIraqiContact(String raw) {
  var n = raw.trim().replaceAll(RegExp(r'[\s()\-]'), '');
  if (n.startsWith('+964')) n = n.substring(1);
  else if (n.startsWith('00964')) n = n.substring(2);
  else if (n.startsWith('07')) n = '964'+n.substring(1);
  return RegExp(r'^9647[0-9]{9}$').hasMatch(n) ? n : null;
}

class AlAniCourierContact extends StatefulWidget {
  const AlAniCourierContact({super.key, required this.orderId});
  final String orderId;
  static const enabled = bool.fromEnvironment('ALANI_COURIER_CONTACT_ENABLED');
  @override
  State<AlAniCourierContact> createState() => _AlAniCourierContactState();
}

class _AlAniCourierContactState extends State<AlAniCourierContact> {
  bool _busy=false;
  SupabaseClient get _db=>Supabase.instance.client;
  void _notice(String text) {
    if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(text)));
  }
  Future<void> _contact(String channel) async {
    if(_busy) return;
    final actor=_db.auth.currentUser?.id;
    if(actor==null) return;
    setState(()=>_busy=true);
    try {
      final raw=await _db.rpc('alani_courier_contact',params:{'p_order_id':widget.orderId});
      if(!mounted || actor!=_db.auth.currentUser?.id) return;
      final number=alAniIraqiContact(raw?.toString()??'');
      if(number==null) { _notice('لا يوجد رقم تواصل صالح.'); return; }
      if(channel=='show') {
        await showDialog<void>(context:context,builder:(ctx)=>AlertDialog(
          title:const Text('رقم الزبون'),
          content:Text('+$number',textDirection:TextDirection.ltr),
          actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('إغلاق'))]));
        return;
      }
      if(channel=='whatsapp') {
        final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
          title:const Text('فتح واتساب'),
          content:const Text('سيُفتح الرقم في واتساب للتواصل بشأن هذا الطلب فقط. أنت ترسل الرسالة بنفسك.'),
          actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('إلغاء')),
            FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('متابعة'))]));
        if(ok!=true || !mounted || actor!=_db.auth.currentUser?.id) return;
        // Re-authorize after the confirmation dialog.
        final fresh=await _db.rpc('alani_courier_contact',params:{'p_order_id':widget.orderId});
        if(!mounted || actor!=_db.auth.currentUser?.id || alAniIraqiContact(fresh?.toString()??'')!=number) return;
      }
      final uri=channel=='call'?Uri(scheme:'tel',path:'+$number'):Uri.https('wa.me','/$number',{'text':'السلام عليكم، معك مندوب السيد إبراهيم العاني بخصوص توصيل طلبك.'});
      if(!await launchUrl(uri,mode:LaunchMode.externalApplication)) _notice('تعذر فتح تطبيق التواصل.');
    }catch(_){_notice('التواصل غير متاح لهذا الطلب أو تعذر الاتصال.');}
    finally{if(mounted)setState(()=>_busy=false);}
  }
  Future<void> _notify(String kind) async {
    if(_busy)return;
    final actor=_db.auth.currentUser?.id;
    if(actor==null)return;
    final label=kind=='courier_near'?'المندوب قريب':'وصل المندوب';
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:Text(label),content:const Text('إرسال تنبيه داخل التطبيق لصاحب الطلب؟'),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('إلغاء')),
        FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('إرسال'))]));
    if(ok!=true||!mounted||actor!=_db.auth.currentUser?.id)return;
    setState(()=>_busy=true);
    try{
      final result=await _db.rpc('alani_courier_notify',params:{'p_order_id':widget.orderId,'p_kind':kind});
      if(mounted&&actor==_db.auth.currentUser?.id)_notice(result=='sent'?'تم تسجيل التبليغ داخل التطبيق.':'تم تسجيل هذا التبليغ سابقاً.');
    }catch(_){_notice('تعذر تسجيل التبليغ.');}
    finally{if(mounted)setState(()=>_busy=false);}
  }
  @override
  Widget build(BuildContext context)=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    Wrap(spacing:8,runSpacing:4,children:[
      OutlinedButton.icon(onPressed:_busy?null:()=>_contact('show'),icon:const Icon(Icons.visibility_outlined),label:const Text('رقم الزبون')),
      OutlinedButton.icon(onPressed:_busy?null:()=>_contact('call'),icon:const Icon(Icons.call),label:const Text('اتصال')),
      OutlinedButton.icon(onPressed:_busy?null:()=>_contact('whatsapp'),icon:const Icon(Icons.chat_outlined),label:const Text('واتساب')),
    ]),
    Wrap(spacing:8,children:[
      TextButton.icon(onPressed:_busy?null:()=>_notify('courier_near'),icon:const Icon(Icons.notifications_outlined),label:const Text('أنا قريب')),
      TextButton.icon(onPressed:_busy?null:()=>_notify('courier_arrived'),icon:const Icon(Icons.notifications_active_outlined),label:const Text('وصلت')),
    ]),
  ]);
}
