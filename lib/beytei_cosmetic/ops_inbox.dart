import 'dart:async';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'api.dart';
import 'communication.dart';
import 'cosmetic_page.dart';

String opsDate(dynamic value) {
  final s=text(value);
  final d=DateTime.tryParse(s.contains('T')?s:s.replaceFirst(' ','T')+'Z')?.toLocal();
  if(d==null)return s;
  String two(int v)=>v.toString().padLeft(2,'0');
  return '${two(d.day)}/${two(d.month)}/${d.year} • ${two(d.hour)}:${two(d.minute)}';
}
String opsDigits(String value)=>value.split('').map((c){
  final a='٠١٢٣٤٥٦٧٨٩'.indexOf(c),b='۰۱۲۳۴۵۶۷۸۹'.indexOf(c);
  return a>=0?a.toString():b>=0?b.toString():c;
}).join();
String? iraqPhone(String value){
  var n=opsDigits(value).replaceAll(RegExp(r'[\s()+-]'),'');
  if(n.startsWith('00964'))n=n.substring(5);
  else if(n.startsWith('964'))n=n.substring(3);
  if(n.startsWith('0'))n=n.substring(1);
  return RegExp(r'^7[0-9]{9}$').hasMatch(n)?'964'+n:null;
}
String opsError(Object e){
  if(e is CosmeticError)return const <String,String>{
    'rest_no_route':'حدّث سيرفر الكوزمتك لتفعيل هذه الميزة.',
    'courier_setup':'يجب ربط نقطة استلام الكوزمتك من لوحة الإدارة أولاً.',
    'courier_login':'تعذر التحقق من حساب نقطة الاستلام.',
    'courier_setup_changed':'تغيرت نقطة الاستلام أو الأجرة. راجع الإدارة.',
    'courier_fields':'تحقق من الاسم والهاتف والعنوان والموقع والأجرة.',
    'fcm_required':'اسمح بإشعارات المدير وانتظر تسجيل الجهاز.',
    'courier_review':'الطلب يحتاج تحققاً. لا تنشئ طلباً جديداً بديلاً عنه.',
    'replacement_pending':'يوجد عرض بديل لم يُحسم بعد.',
    'replacement_changed':'تغير الطلب أو العرض؛ حدّث تفاصيل الطلب.',
    'replacement_unsupported':'هذا الطلب لا يدعم الاستبدال الآلي. راجع الإدارة.',
    'replacement_review':'توقف التعديل للمراجعة. لا تعاود تطبيقه.',
    'stock_review':'تعذر التحقق من سجل المخزون. راجع الإدارة.',
    'stock_changed':'تغير السعر أو المخزون. اختر بديلًا متاحاً.',
    'order_closed':'لا يمكن تعديل طلب منتهٍ.',
    'forbidden':'لا تملك صلاحية تنفيذ هذه العملية.',
  }[e.code]??e.message;
  return 'تعذر إكمال العملية. حاول مرة أخرى.';
}
void opsToast(BuildContext context,Object e){
  if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(opsError(e))));
}
Future<void> opsLaunch(BuildContext context,Uri uri)async{
  try{
    if(!await launchUrl(uri,mode:LaunchMode.externalApplication))throw StateError('unavailable');
  }catch(_){
    if(context.mounted)opsToast(context,CosmeticError('open','تعذر فتح التطبيق المطلوب على جهازك.',0));
  }
}
class OpsTag extends StatelessWidget{
  final String label;final Color color;
  const OpsTag({super.key,required this.label,required this.color});
  @override Widget build(BuildContext context)=>Container(
    padding:const EdgeInsets.symmetric(horizontal:10,vertical:5),
    decoration:BoxDecoration(color:color.withOpacity(.10),borderRadius:BorderRadius.circular(20)),
    child:Text(label,style:TextStyle(color:color,fontSize:12,fontWeight:FontWeight.w600)),
  );
}
class CosmeticContactActions extends StatelessWidget{
  final CosmeticApi api;final int visitor;final String phone;final bool includeChat;
  const CosmeticContactActions({super.key,required this.api,required this.visitor,this.phone='',this.includeChat=true});
  @override Widget build(BuildContext context){
    final n=api.isManager?iraqPhone(phone):null;
    return Wrap(spacing:6,runSpacing:4,children:[
      if(includeChat)OutlinedButton.icon(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>CosmeticChat(api:api,visitorId:visitor))),icon:const Icon(Icons.chat_bubble_outline,size:18),label:const Text('محادثة')),
      OutlinedButton.icon(onPressed:()=>startCosmeticCall(context,api,visitor),icon:const Icon(Icons.call_outlined,size:18),label:const Text('اتصال مجاني')),
      if(n!=null)...[
        OutlinedButton.icon(onPressed:()=>opsLaunch(context,Uri(scheme:'tel',path:'+'+n)),icon:const Icon(Icons.phone,size:18),label:const Text('اتصال')),
        OutlinedButton.icon(onPressed:()=>opsLaunch(context,Uri.https('wa.me','/'+n)),icon:const Icon(Icons.chat_outlined,color:Color(0xff16864b),size:18),label:const Text('واتساب',style:TextStyle(color:Color(0xff16864b)))),
      ],
    ]);
  }
}
class CosmeticInbox extends StatefulWidget{
  final bool active;final ValueChanged<int> onUnanswered;
  const CosmeticInbox({super.key,required this.active,required this.onUnanswered});
  @override State<CosmeticInbox> createState()=>_CosmeticInboxState();
}
class _CosmeticInboxState extends State<CosmeticInbox>{
  static const labels={'all':'الجميع','unread':'غير المقروءة','unanswered':'لم يتم الرد','answered':'تم الرد'};
  String filter='all';List<Json> items=[];Json? counts;bool busy=false,hasMore=false;String? error;int page=1,generation=0;Timer? timer;
  @override void initState(){
    super.initState();if(widget.active)unawaited(load());
    timer=Timer.periodic(const Duration(seconds:12),(_){
      if(mounted&&widget.active&&ModalRoute.of(context)?.isCurrent==true&&WidgetsBinding.instance.lifecycleState==AppLifecycleState.resumed&&page==1)unawaited(load(quiet:true));
    });
  }
  @override void didUpdateWidget(covariant CosmeticInbox old){super.didUpdateWidget(old);if(widget.active&&!old.active)unawaited(load());}
  Future<void> load({bool more=false,bool quiet=false,bool restart=false})async{
    if(busy&&!restart)return;
    final g=++generation,p=more?page+1:1,f=filter;
    setState(()=>busy=true);
    try{
      final r=await CosmeticApi.manager.get('/manager/conversations',query:{'page':'$p','filter':f});
      if(!mounted||g!=generation)return;
      if(r['counts'] is! Map)throw CosmeticError('rest_no_route','',404);
      final list=rows(r['items']),c=asJson(r['counts']);
      setState((){items=more?[...items,...list.where((x)=>!items.any((i)=>i['visitor_id']==x['visitor_id']))]:list;counts=c;page=p;hasMore=r['has_more']==true;error=null;});
      widget.onUnanswered(integer(c['unanswered']));
    }catch(e){if(mounted&&g==generation)setState(()=>error=opsError(e));}
    finally{if(mounted&&g==generation)setState(()=>busy=false);}
  }
  Future<void> open(Json x)async{
    await Navigator.push(context,MaterialPageRoute(builder:(_)=>CosmeticChat(api:CosmeticApi.manager,visitorId:integer(x['visitor_id']))));
    if(mounted)await load(restart:true);
  }
  @override void dispose(){timer?.cancel();super.dispose();}
  @override Widget build(BuildContext context){
    final scheme=Theme.of(context).colorScheme;
    return Column(children:[
      Padding(padding:const EdgeInsets.fromLTRB(14,14,14,6),child:Container(
        padding:const EdgeInsets.all(16),decoration:BoxDecoration(color:cosmeticBlue.withOpacity(.09),borderRadius:BorderRadius.circular(18)),
        child:Row(children:[
          const Icon(Icons.mark_chat_unread_outlined,color:cosmeticBlue,size:30),const SizedBox(width:12),
          Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text(counts==null?'المحادثات':'${integer(counts!['unanswered'])} محادثة تنتظر الرد',style:const TextStyle(fontWeight:FontWeight.bold,fontSize:17)),
            Text(counts==null?'متابعة رسائل الزبائن':'${integer(counts!['unread_messages'])} رسالة غير مقروءة',style:TextStyle(color:scheme.onSurfaceVariant)),
          ])),IconButton(tooltip:'تحديث',onPressed:busy?null:()=>load(),icon:const Icon(Icons.refresh)),
        ]),
      )),
      SingleChildScrollView(scrollDirection:Axis.horizontal,padding:const EdgeInsets.symmetric(horizontal:12),child:Row(children:[
        for(final e in labels.entries)Padding(padding:const EdgeInsets.only(left:6),child:ChoiceChip(
          label:Text(e.value+(counts==null?'':' (${integer(counts![e.key])})')),
          selected:filter==e.key,onSelected:(_){if(filter==e.key)return;setState((){filter=e.key;items=[];page=1;error=null;hasMore=false;});unawaited(load(restart:true));},
        )),
      ])),
      if(busy)const LinearProgressIndicator(),
      Expanded(child:RefreshIndicator(onRefresh:()=>load(restart:true),child:ListView(
        padding:const EdgeInsets.fromLTRB(12,8,12,24),physics:const AlwaysScrollableScrollPhysics(),children:[
          if(error!=null)ListTile(title:Text(error!),trailing:TextButton(onPressed:()=>load(restart:true),child:const Text('إعادة المحاولة'))),
          if(!busy&&items.isEmpty&&error==null)const Padding(padding:EdgeInsets.all(28),child:Center(child:Text('لا توجد محادثات في هذا التصنيف'))),
          for(final x in items)Card(elevation:0,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(16),side:BorderSide(color:scheme.outlineVariant)),child:InkWell(
            borderRadius:BorderRadius.circular(16),onTap:()=>open(x),child:Padding(padding:const EdgeInsets.all(12),child:Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
              CircleAvatar(backgroundColor:cosmeticBlue.withOpacity(.1),foregroundColor:cosmeticBlue,child:const Icon(Icons.person_outline)),const SizedBox(width:10),
              Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                Text('زبون #${x['visitor_id']}',style:const TextStyle(fontWeight:FontWeight.w700,fontSize:16)),
                const SizedBox(height:4),Text((x['sender']=='manager'?'أنت: ':'')+text(x['last_message']),maxLines:2,overflow:TextOverflow.ellipsis),
                const SizedBox(height:7),Text(opsDate(x['last_seen']),style:TextStyle(color:scheme.onSurfaceVariant,fontSize:11)),
                const SizedBox(height:6),Wrap(spacing:5,runSpacing:4,children:[
                  OpsTag(label:x['unanswered']==true?'ينتظر الرد':'تم الرد',color:x['unanswered']==true?Colors.orange.shade800:Colors.green.shade700),
                  if(integer(x['unread_count'])>0)OpsTag(label:'${integer(x['unread_count'])} غير مقروءة',color:cosmeticBlue),
                ]),
              ])),IconButton(tooltip:'اتصال مجاني',icon:const Icon(Icons.call_outlined,color:cosmeticBlue),onPressed:()=>startCosmeticCall(context,CosmeticApi.manager,integer(x['visitor_id']))),
            ]))),
          ),
          if(hasMore)TextButton(onPressed:busy?null:()=>load(more:true),child:const Text('عرض المزيد')),
        ],
      ))),
    ]);
  }
}
