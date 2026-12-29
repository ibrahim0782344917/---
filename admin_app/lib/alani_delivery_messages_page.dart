import 'dart:async';
import 'package:flutter/material.dart';
import 'admin_api.dart';

class AlAniDeliveryMessagesPage extends StatefulWidget {
  const AlAniDeliveryMessagesPage({super.key});
  static const enabled=bool.fromEnvironment('ALANI_COURIER_CONTACT_ENABLED');
  @override
  State<AlAniDeliveryMessagesPage> createState()=>_AlAniDeliveryMessagesPageState();
}
class _AlAniDeliveryMessagesPageState extends State<AlAniDeliveryMessagesPage>{
  late Future<List<Map<String,dynamic>>> _rows;
  bool _busy=false;
  late final String? _actor;
  bool _sessionChanged=false;
  StreamSubscription<dynamic>? _auth;
  bool get _sameActor=>!_sessionChanged&&_actor!=null&&_actor==AdminApi.client.auth.currentUser?.id;
  static const _labels={'placed':'طلب جديد','accepted':'تأكيد الطلب','preparing':'التجهيز','ready':'جاهز','out_for_delivery':'خرج للتوصيل','delivered':'تم التسليم','cancelled':'إلغاء الطلب','rejected':'رفض الطلب','courier_near':'المندوب قريب','courier_arrived':'وصل المندوب'};
  @override
  void initState(){
    super.initState();
    _actor=AdminApi.client.auth.currentUser?.id;
    _rows=_load();
    _auth=AdminApi.client.auth.onAuthStateChange.listen((_){
      if(mounted&&!_sameActor)setState((){_sessionChanged=true;_rows=Future.value(<Map<String,dynamic>>[]);});
    });
  }
  @override
  void dispose(){_auth?.cancel();super.dispose();}
  Future<List<Map<String,dynamic>>> _load()async{
    if(!_sameActor)return [];
    final raw=await AdminApi.client.rpc('alani_admin_delivery_templates');
    if(!_sameActor)throw StateError('SESSION_CHANGED');
    return (raw as List).map((x)=>Map<String,dynamic>.from(x as Map)).toList();
  }
  void _reload(){if(mounted&&_sameActor)setState(()=>_rows=_load());}
  Future<void> _edit(Map<String,dynamic> row)async{
    if(!_sameActor||_busy)return;
    final token=AdminApi.client.auth.currentSession?.accessToken;
    final controller=TextEditingController(text:row['message'].toString());
    final value=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(
      title:Text(_labels[row['kind']]??'رسالة'),
      content:TextField(controller:controller,maxLength:180,maxLines:3,decoration:const InputDecoration(labelText:'نص التبليغ')),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('إلغاء')),FilledButton(onPressed:()=>Navigator.pop(ctx,controller.text.trim()),child:const Text('حفظ'))]));
    controller.dispose();
    if(value==null||value.isEmpty||!mounted||!_sameActor||token==null||token!=AdminApi.client.auth.currentSession?.accessToken)return;
    setState(()=>_busy=true);
    try{
      await AdminApi.client.rpc('alani_admin_set_delivery_template',params:{'p_kind':row['kind'],'p_message':value});
      _reload();
    }catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تعذر الحفظ. تحقق من صلاحية المدير والتحقق بخطوتين.')));}
    finally{if(mounted)setState(()=>_busy=false);}
  }
  @override
  Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('رسائل التوصيل'),actions:[IconButton(onPressed:_busy?null:_reload,icon:const Icon(Icons.refresh))]),body:
    FutureBuilder<List<Map<String,dynamic>>>(future:_rows,builder:(context,snapshot){
      if(!_sameActor)return const Center(child:Text('أعد فتح الصفحة بالحساب الحالي.'));
      if(snapshot.hasError)return Center(child:TextButton(onPressed:_reload,child:const Text('غير متاح — إعادة المحاولة')));
      if(snapshot.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
      return ListView(children:[
        const ListTile(title:Text('قوالب التبليغ داخل التطبيق'),subtitle:Text('رسائل حالة الطلب تلقائية؛ رسائل قرب المندوب ووصوله يرسلها المندوب.')),
        for(final row in snapshot.data??<Map<String,dynamic>>[])ListTile(title:Text(_labels[row['kind']]??'رسالة'),subtitle:Text(row['message'].toString()),trailing:IconButton(onPressed:_busy?null:()=>_edit(row),icon:const Icon(Icons.edit_outlined))),
      ]);
    }));
}
