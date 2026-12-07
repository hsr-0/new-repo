import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../services/verified_delivery_location.dart';
import 'api.dart';
import 'cosmetic_page.dart';
import 'ops_inbox.dart';

class CosmeticCourierPanel extends StatefulWidget{
  final bool active;
  const CosmeticCourierPanel({super.key,required this.active});
  @override State<CosmeticCourierPanel> createState()=>_CosmeticCourierPanelState();
}
class _CosmeticCourierPanelState extends State<CosmeticCourierPanel>{
  Json? config;List<Json> items=[];bool busy=false,more=false,checking=false;
  int page=1;String? error,configError;Timer? timer;
  @override void initState(){
    super.initState();if(widget.active)unawaited(loadConfig());
    timer=Timer.periodic(const Duration(seconds:12),(_){
      if(mounted&&widget.active&&ModalRoute.of(context)?.isCurrent==true&&WidgetsBinding.instance.lifecycleState==AppLifecycleState.resumed&&page==1)unawaited(load());
    });
  }
  @override void didUpdateWidget(covariant CosmeticCourierPanel old){super.didUpdateWidget(old);if(widget.active&&!old.active)unawaited(loadConfig());}
  Future<void> loadConfig()async{
    if(checking)return;setState(()=>checking=true);
    try{final r=await CosmeticApi.manager.get('/manager/couriers/config');if(mounted)setState((){config=r;configError=null;});}
    catch(e){if(mounted)setState(()=>configError=opsError(e));}
    finally{if(mounted)setState(()=>checking=false);}
    if(mounted)await load();
  }
  Future<void> load({bool next=false})async{
    if(busy)return;setState(()=>busy=true);
    try{final p=next?page+1:1,r=await CosmeticApi.manager.get('/manager/couriers',query:{'page':'$p'});if(mounted)setState((){final a=rows(r['items']);items=next?[...items,...a]:a;page=p;more=a.length==30;error=null;});}
    catch(e){if(mounted)setState(()=>error=opsError(e));}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> create()async{
    if(config==null)return;
    await Navigator.push(context,MaterialPageRoute(builder:(_)=>CosmeticCourierForm(config:config!)));
    if(mounted)await load();
  }
  Future<void> retry(Json x)async{
    if(busy)return;
    final ok=await showDialog<bool>(context:context,builder:(c)=>rtl(AlertDialog(title:const Text('إعادة محاولة نفس الطلب؟'),content:const Text('سيُستخدم رقم الطلب المحفوظ نفسه. لا تُنشئ طلباً جديداً إذا لم يُحسم هذا الطلب.'),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('رجوع')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('متابعة'))])));
    if(ok!=true||!mounted||busy)return;setState(()=>busy=true);
    try{await CosmeticApi.manager.post('/manager/couriers',{'request_id':x['request_id'],'retry':true});}
    catch(e){if(mounted)opsToast(context,e);}
    finally{if(mounted){setState(()=>busy=false);await load();}}
  }
  String courierLabel(Json x){
    final state=text(x['state']);
    if(state=='sent')return {'pending':'بانتظار المندوب','accepted':'تم قبول الطلب','at_store':'وصل لنقطة الاستلام','picked_up':'في الطريق للزبون','delivered':'تم التوصيل','cancelled':'ملغي','completed':'تم التوصيل','processing':'بانتظار المندوب','on-hold':'بانتظار المندوب','failed':'تعذر إتمامه'}[text(x['status'])]??'تم الإرسال';
    return {'queued':'في طابور الإرسال','sending':'جاري الإرسال','saved':'محفوظ • بانتظار تأكيد الإرسال','unknown':'لم يتأكد الإرسال','needs_device':'جهاز المدير يحتاج تفعيل الإشعارات','setup_error':'إعداد نقطة الاستلام يحتاج مراجعة'}[state]??'قيد المراجعة';
  }
  @override void dispose(){timer?.cancel();super.dispose();}
  @override Widget build(BuildContext context)=>RefreshIndicator(onRefresh:loadConfig,child:ListView(
    padding:const EdgeInsets.all(14),physics:const AlwaysScrollableScrollPhysics(),children:[
      Container(padding:const EdgeInsets.all(16),decoration:BoxDecoration(color:cosmeticBlue.withOpacity(.08),borderRadius:BorderRadius.circular(18)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        const Text('طلبات المندوبين',style:TextStyle(fontSize:21,fontWeight:FontWeight.w800)),
        Text(config==null?'يتطلب ربط نقطة استلام معتمدة من لوحة الإدارة.':'${config!['name']} • ${config!['zone_name']}'),
        const SizedBox(height:8),
        const Text('استدعاء مندوب بأجرة مستقلة، دون تغيير مبلغ طلبات الكوزمتك.'),
        if(configError!=null)Text(configError!,style:TextStyle(color:Colors.orange.shade800)),
        if(config!=null&&config!['worker_ready']!=true)const Text('عامل الإرسال يحتاج تحققاً من الإدارة.'),
        const SizedBox(height:10),
        FilledButton.icon(onPressed:config==null||configError!=null||config!['worker_ready']!=true?null:create,icon:const Icon(Icons.local_shipping_outlined),label:const Text('طلب مندوب جديد')),
        TextButton.icon(onPressed:checking?null:loadConfig,icon:const Icon(Icons.refresh),label:const Text('تحديث')),
      ])),
      if(busy||checking)const LinearProgressIndicator(),
      if(error!=null)Text(error!),
      if(!busy&&items.isEmpty&&error==null)const Padding(padding:EdgeInsets.all(18),child:Center(child:Text('لا توجد طلبات مندوبين بعد'))),
      for(final x in items)Card(elevation:0,child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(children:[Expanded(child:Text(text(x['name']),style:const TextStyle(fontWeight:FontWeight.bold,fontSize:17))),Text(money(x['fee']),style:const TextStyle(fontWeight:FontWeight.bold,color:cosmeticBlue))]),
        const SizedBox(height:6),OpsTag(label:courierLabel(x),color:x['state']=='sent'?Colors.green.shade700:Colors.orange.shade800),
        if(integer(x['source_order_id'])>0)Text('رقم طلب المندوب: ${x['source_order_id']}'),
        Text(opsDate(x['created']),style:const TextStyle(fontSize:12)),
        Text(text(x['address'])),Text('هاتف الزبون: ${x['phone']}'),
        if(text(x['driver_name']).isNotEmpty)Text('المندوب: ${x['driver_name']}'),
        if(iraqPhone(text(x['driver_phone']))!=null)TextButton.icon(onPressed:()=>opsLaunch(context,Uri(scheme:'tel',path:'+'+iraqPhone(text(x['driver_phone']))!)),icon:const Icon(Icons.call),label:const Text('اتصال بالمندوب')),
        if(['unknown','setup_error','needs_device'].contains(x['state']))OutlinedButton(onPressed:busy?null:()=>retry(x),child:const Text('إعادة محاولة الطلب نفسه')),
      ]))),
      if(more&&items.isNotEmpty)TextButton(onPressed:busy?null:()=>load(next:true),child:const Text('المزيد')),
    ],
  ));
}

class CosmeticCourierForm extends StatefulWidget{
  final Json config;
  const CosmeticCourierForm({super.key,required this.config});
  @override State<CosmeticCourierForm> createState()=>_CosmeticCourierFormState();
}
class _CosmeticCourierFormState extends State<CosmeticCourierForm>{
  final name=TextEditingController(),phone=TextEditingController(),address=TextEditingController(),notes=TextEditingController();
  VerifiedDeliveryLocation? point;int? fee;Json? staged;bool busy=false,restoring=true;String? restoreError;
  String get storageKey=>'bc107_pending_courier_${integer(widget.config['manager_user_id'])}';
  List<int> get fees=>(widget.config['fees'] as List? ?? []).map(integer).where((n)=>n>0).toList();
  @override void initState(){super.initState();unawaited(restore());}
  Future<void> restore()async{
    try{
      if(integer(widget.config['manager_user_id'])<=0)throw StateError('account');
      final raw=await CosmeticApi.storage.read(key:storageKey);
      if(mounted)setState(()=>staged=raw==null?null:asJson(jsonDecode(raw)));
    }catch(_){if(mounted)setState(()=>restoreError='تعذر التحقق من طلب المندوب المحفوظ. أعد فتح الصفحة.');}
    finally{if(mounted)setState(()=>restoring=false);}
  }
  Future<void> map()async{
    final p=await Navigator.push<VerifiedDeliveryLocation>(context,MaterialPageRoute(builder:(_)=>CosmeticMapPicker(lat:point?.latitude??double.tryParse(text(widget.config['pickup_lat'])),lng:point?.longitude??double.tryParse(text(widget.config['pickup_lng'])))));
    if(p!=null&&mounted)setState(()=>point=p);
  }
  Future<void> submit()async{
    if(busy||restoring||restoreError!=null)return;
    if(staged==null){
      final n=iraqPhone(phone.text);
      if(name.text.trim().isEmpty||n==null||address.text.trim().length<5||point==null||fee==null){
        opsToast(context,CosmeticError('courier_fields','',422));return;
      }
      final yes=await showDialog<bool>(context:context,builder:(c)=>rtl(AlertDialog(title:const Text('تأكيد طلب المندوب'),content:Text('الزبون: ${name.text.trim()}\nأجرة المندوب: ${money(fee)}\nسيُرسل الطلب إلى نظام السائقين.'),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('رجوع')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('إرسال الطلب'))])));
      if(yes!=true||!mounted||busy)return;
      staged={'request_id':const Uuid().v4(),'name':name.text.trim(),'phone':'0'+n.substring(3),'address':address.text.trim(),'notes':notes.text.trim(),'lat':point!.latitude,'lng':point!.longitude,'fee':fee,'device_platform':defaultTargetPlatform==TargetPlatform.iOS?'ios':'android'};
    }
    setState(()=>busy=true);
    try{
      await CosmeticApi.storage.write(key:storageKey,value:jsonEncode(staged));
      final r=await CosmeticApi.manager.post('/manager/couriers',staged!);
      if(r['request_id']!=staged!['request_id'])throw StateError('unknown');
      await CosmeticApi.storage.delete(key:storageKey);
      if(mounted)Navigator.pop(context,true);
    }on CosmeticError catch(e){
      if(['courier_fields','invalid_request','courier_setup','rate_limit'].contains(e.code)){
        try{await CosmeticApi.storage.delete(key:storageKey);if(mounted)setState(()=>staged=null);}catch(_){}
      }
      if(mounted)opsToast(context,e);
    }catch(e){if(mounted)opsToast(context,e);}
    finally{if(mounted)setState(()=>busy=false);}
  }
  @override void dispose(){name.dispose();phone.dispose();address.dispose();notes.dispose();super.dispose();}
  @override Widget build(BuildContext context)=>rtl(Scaffold(appBar:AppBar(title:const Text('طلب مندوب')),body:ListView(padding:const EdgeInsets.all(16),children:[
    Text('نقطة الاستلام: ${widget.config['name']}',style:const TextStyle(fontWeight:FontWeight.bold,fontSize:17)),
    Text('منطقة التوزيع: ${widget.config['zone_name']}'),
    if(restoring)const LinearProgressIndicator(),
    if(restoreError!=null)Text(restoreError!),
    if(!restoring&&restoreError==null)...[
      if(staged!=null)...[
        const SizedBox(height:12),const Text('طلب سابق محفوظ للتحقق. لا تنشئ طلباً آخر قبل التأكد.'),
        Text('${staged!['name']} • ${money(staged!['fee'])}'),Text(text(staged!['address'])),
      ]else...[
        TextField(controller:name,maxLength:100,enabled:!busy,decoration:const InputDecoration(labelText:'اسم الزبون')),
        TextField(controller:phone,maxLength:20,enabled:!busy,keyboardType:TextInputType.phone,decoration:const InputDecoration(labelText:'رقم هاتف الزبون')),
        TextField(controller:address,maxLength:350,enabled:!busy,decoration:const InputDecoration(labelText:'عنوان التوصيل وأقرب نقطة دالة')),
        OutlinedButton.icon(onPressed:busy?null:map,icon:const Icon(Icons.map_outlined),label:Text(point==null?'تحديد موقع الزبون من الخريطة':'تم تحديد الموقع • تعديل')),
        TextField(controller:notes,maxLength:500,maxLines:3,enabled:!busy,decoration:const InputDecoration(labelText:'ملاحظات للمندوب (اختياري)')),
        const Text('أجرة المندوب',style:TextStyle(fontWeight:FontWeight.bold)),
        Wrap(spacing:8,children:[for(final f in fees)ChoiceChip(label:Text(money(f)),selected:fee==f,onSelected:busy?null:(_)=>setState(()=>fee=f))]),
      ],
      const SizedBox(height:16),
      FilledButton.icon(onPressed:busy?null:submit,icon:const Icon(Icons.local_shipping_outlined),label:Text(busy?'جاري حفظ الطلب...':staged!=null?'التحقق من الطلب نفسه':'إرسال طلب المندوب')),
    ],
  ])));
}
