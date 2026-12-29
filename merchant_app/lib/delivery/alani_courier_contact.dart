import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

/// Never place the phone in the task list, logs, preferences or a persistent cache.
String? alAniIraqiContact(String raw) {
  var n = raw.trim().replaceAll(RegExp(r'[\s()\-]'), '');
  if (n.startsWith('+964')) {
    n = n.substring(1);
  } else if (n.startsWith('00964')) {
    n = n.substring(2);
  } else if (n.startsWith('07')) {
    n = '964${n.substring(1)}';
  }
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
  bool _sameSession(String? token, String orderId)=>mounted && token!=null && token==_db.auth.currentSession?.accessToken && widget.orderId==orderId && WidgetsBinding.instance.lifecycleState==AppLifecycleState.resumed;
  void _notice(String text) {
    if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(text)));
  }
  Future<void> _contact(String channel) async {
    if(_busy) return;
    final token=_db.auth.currentSession?.accessToken;
    final orderId=widget.orderId;
    if(!_sameSession(token,orderId)) return;
    setState(()=>_busy=true);
    try {
      final raw=await _db.rpc('alani_courier_contact',params:{'p_order_id':widget.orderId});
      if(!mounted || !_sameSession(token,orderId)) return;
      final number=alAniIraqiContact(raw?.toString()??'');
      if(number==null) { _notice('لا يوجد رقم تواصل صالح.'); return; }
      if(channel=='show') {
        await showDialog<void>(context:context,builder:(ctx)=>AlAniContactNumberDialog(
          number:number,
          sessionValid:()=>_sameSession(token,orderId),
          reauthorize:()async {
            if(!_sameSession(token,orderId))return false;
            final fresh=await _db.rpc('alani_courier_contact',params:{'p_order_id':orderId});
            return _sameSession(token,orderId)&&alAniIraqiContact(fresh?.toString()??'')==number;
          },
          authChanges:_db.auth.onAuthStateChange,
        ));
        return;
      }
      if(channel=='whatsapp') {
        final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
          title:const Text('فتح واتساب'),
          content:const Text('سيُفتح الرقم في واتساب للتواصل بشأن هذا الطلب فقط. أنت ترسل الرسالة بنفسك.'),
          actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('إلغاء')),
            FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('متابعة'))]));
        if(ok!=true || !_sameSession(token,orderId)) return;
        // Re-authorize after the confirmation dialog.
        final fresh=await _db.rpc('alani_courier_contact',params:{'p_order_id':widget.orderId});
        if(!_sameSession(token,orderId) || alAniIraqiContact(fresh?.toString()??'')!=number) return;
      }
      final uri=channel=='call'?Uri(scheme:'tel',path:'+$number'):Uri.https('wa.me','/$number',{'text':'السلام عليكم، معك مندوب السيد إبراهيم العاني بخصوص توصيل طلبك.'});
      if(!await launchUrl(uri,mode:LaunchMode.externalApplication)) _notice('تعذر فتح تطبيق التواصل.');
    }catch(_){_notice('التواصل غير متاح لهذا الطلب أو تعذر الاتصال.');}
    finally{if(mounted)setState(()=>_busy=false);}
  }
  Future<void> _notify(String kind) async {
    if(_busy)return;
    final token=_db.auth.currentSession?.accessToken;
    final orderId=widget.orderId;
    if(!_sameSession(token,orderId))return;
    setState(()=>_busy=true);
    try{
    final label=kind=='courier_near'?'المندوب قريب':'وصل المندوب';
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:Text(label),content:const Text('إرسال تنبيه داخل التطبيق لصاحب الطلب؟'),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('إلغاء')),
        FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('إرسال'))]));
    if(ok!=true||!_sameSession(token,orderId))return;
      final result=await _db.rpc('alani_courier_notify',params:{'p_order_id':widget.orderId,'p_kind':kind});
      if(_sameSession(token,orderId)){
        if(result=='sent'){
          _notice('تم تسجيل التبليغ داخل التطبيق.');
        }else if(result=='duplicate'){
          _notice('تم تسجيل هذا التبليغ سابقاً.');
        }else{
          _notice('تعذر تأكيد التبليغ.');
        }
      }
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

/// Short-lived, foreground-only display; no phone persistence. Fail closed on
/// session/lifecycle changes, expired display, or server denial.
class AlAniContactNumberDialog extends StatefulWidget {
  const AlAniContactNumberDialog({super.key,required this.number,required this.sessionValid,required this.reauthorize,required this.authChanges});
  final String number;
  final bool Function() sessionValid;
  final Future<bool> Function() reauthorize;
  final Stream<dynamic> authChanges;
  @override
  State<AlAniContactNumberDialog> createState()=>_AlAniContactNumberDialogState();
}
class _AlAniContactNumberDialogState extends State<AlAniContactNumberDialog> with WidgetsBindingObserver {
  bool _visible=true;
  bool _checking=false;
  Timer? _expiry,_poll;
  StreamSubscription<dynamic>? _auth;
  @override
  void initState(){
    super.initState();
    _visible=widget.sessionValid();
    WidgetsBinding.instance.addObserver(this);
    _auth=widget.authChanges.listen((_) { if(!widget.sessionValid())_hide(); });
    _expiry=Timer(const Duration(seconds:10),_hide);
    _poll=Timer.periodic(const Duration(seconds:3),(_)=>_check());
  }
  void _hide(){
    _expiry?.cancel();_poll?.cancel();
    if(mounted&&_visible)setState(()=>_visible=false);
  }
  Future<void> _check()async{
    if(!_visible||_checking)return;
    if(!widget.sessionValid()){_hide();return;}
    _checking=true;
    try{
      if(!await widget.reauthorize().timeout(const Duration(seconds:3))||!mounted||!widget.sessionValid())_hide();
    }catch(_){_hide();}
    finally{_checking=false;}
  }
  @override
  void didChangeAppLifecycleState(AppLifecycleState state){if(state!=AppLifecycleState.resumed)_hide();}
  @override
  void dispose(){_expiry?.cancel();_poll?.cancel();_auth?.cancel();WidgetsBinding.instance.removeObserver(this);super.dispose();}
  @override
  Widget build(BuildContext context)=>AlertDialog(
    title:const Text('رقم الزبون'),
    content:Text(_visible&&widget.sessionValid()?'+${widget.number}':'انتهى عرض الرقم. أعد طلبه عند الحاجة.',textDirection:_visible&&widget.sessionValid()?TextDirection.ltr:TextDirection.rtl),
    actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('إغلاق'))]);
}
