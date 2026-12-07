import 'dart:async';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import 'api.dart';
import 'cosmetic_page.dart';
import 'ops_inbox.dart';

class CosmeticOrderCard extends StatefulWidget {
  final Json order;
  final CosmeticApi api;
  final bool manager;
  final Future<void> Function() onChanged;
  const CosmeticOrderCard({super.key,required this.order,required this.api,required this.manager,required this.onChanged});
  @override State<CosmeticOrderCard> createState()=>_CosmeticOrderCardState();
}
class _CosmeticOrderCardState extends State<CosmeticOrderCard>{
  bool busy=false;
  Json get o=>widget.order;
  Json? get replacement=>o['replacement'] is Map?asJson(o['replacement']):null;
  bool get active=>['processing','on-hold'].contains(o['status']);
  bool get locked=>['pending','approved','applying','review'].contains(replacement?['state']);
  Future<bool> confirm(String title,String message)async=>await showDialog<bool>(context:context,builder:(c)=>rtl(AlertDialog(title:Text(title),content:Text(message),actions:[
    TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('رجوع')),
    FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('تأكيد')),
  ])))==true;
  Future<void> mutate(String path,Json data)async{
    if(busy)return;setState(()=>busy=true);
    try{await widget.api.post(path,data);if(mounted)await widget.onChanged();}
    catch(e){if(mounted){opsToast(context,e);await widget.onChanged();}}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> decide(String action)async{
    final r=replacement;if(r==null||busy)return;
    final title={'accept':'قبول البديل','decline':'رفض البديل','withdraw':'سحب عرض البديل','apply':'اعتماد الاستبدال'}[action]!;
    final msg=action=='accept'?'سيصبح المبلغ المقترح ${money(r['order_total_after'])} بعد اعتماد المدير.':
      action=='apply'?'سيتم تغيير الصنف والمخزون والمبلغ في الطلب بناءً على موافقة الزبون.':
      action=='withdraw'?'سيبقى الطلب الأصلي دون تغيير.':'سيبقى الطلب الأصلي بانتظار التواصل مع خبيرة العناية.';
    if(!await confirm(title,msg)||!mounted)return;
    await mutate('/orders/${o['id']}/replacement',{'action':action,'request_id':r['id']});
  }
  Future<void> propose(Json line)async{
    await Navigator.push(context,MaterialPageRoute(builder:(_)=>CosmeticReplacementPicker(order:o,line:line)));
    if(mounted)await widget.onChanged();
  }
  Color color(String s)=>s=='completed'?Colors.green.shade700:s=='cancelled'||s=='failed'?Colors.red.shade700:s=='on-hold'?Colors.orange.shade800:cosmeticBlue;
  Widget replacementPanel(Json r){
    final state=text(r['state']);
    final label={'pending':'بانتظار موافقة الزبون','approved':'وافق الزبون • بانتظار الاعتماد','declined':'رفض الزبون البديل','withdrawn':'تم سحب العرض','applied':'تم اعتماد الاستبدال','applying':'الاستبدال قيد المراجعة','review':'يحتاج مراجعة الإدارة'}[state]??'عرض بديل';
    return Container(
      padding:const EdgeInsets.all(12),margin:const EdgeInsets.only(top:12),
      decoration:BoxDecoration(color:Colors.orange.withOpacity(.07),borderRadius:BorderRadius.circular(14),border:Border.all(color:Colors.orange.withOpacity(.35))),
      child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        const Row(children:[Icon(Icons.swap_horiz,color:Colors.deepOrange),SizedBox(width:6),Expanded(child:Text('استبدال منتج غير متوفر',style:TextStyle(fontWeight:FontWeight.bold)))]),
        const SizedBox(height:8),OpsTag(label:label,color:state=='applied'?Colors.green.shade700:Colors.orange.shade800),
        const SizedBox(height:8),
        Text('المنتج السابق: ${r['old_name']} × ${r['qty']}'),
        Text('البديل: ${r['new_name']} × ${r['qty']}',style:const TextStyle(fontWeight:FontWeight.w600)),
        if(text(r['reason']).isNotEmpty)Text('ملاحظة: ${r['reason']}'),
        const SizedBox(height:6),
        Text('المبلغ قبل التعديل: ${money(r['order_total_before'])}'),
        Text('${state=='applied'?'المبلغ بعد الاعتماد':'المبلغ المقترح'}: ${money(r['order_total_after'])}',style:const TextStyle(fontWeight:FontWeight.bold,color:cosmeticBlue)),
        const Text('أجرة التوصيل الأصلية لا تتغير.',style:TextStyle(fontSize:12)),
        if(!widget.manager&&active&&state=='pending')Wrap(spacing:8,children:[
          FilledButton(onPressed:busy?null:()=>decide('accept'),child:const Text('أوافق على البديل')),
          OutlinedButton(onPressed:busy?null:()=>decide('decline'),child:const Text('رفض')),
        ]),
        if(widget.manager&&active&&['pending','approved'].contains(state))Wrap(spacing:8,children:[
          if(state=='approved')FilledButton(onPressed:busy?null:()=>decide('apply'),child:const Text('اعتماد الاستبدال')),
          OutlinedButton(onPressed:busy?null:()=>decide('withdraw'),child:const Text('سحب العرض')),
        ]),
        if(state=='applying'||state=='review')const Text('لا تكرر التعديل؛ تواصل مع الإدارة للتحقق من الطلب والمخزون.'),
      ]),
    );
  }
  @override Widget build(BuildContext context){
    final status=text(o['status']),c=color(status),scheme=Theme.of(context).colorScheme;
    final items=rows(o['items']),r=replacement;
    return Card(elevation:0,margin:const EdgeInsets.only(bottom:12),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(20),side:BorderSide(color:scheme.outlineVariant)),
      child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Container(width:44,height:44,decoration:BoxDecoration(color:c.withOpacity(.10),borderRadius:BorderRadius.circular(13)),child:Icon(Icons.shopping_bag_outlined,color:c)),
          const SizedBox(width:10),
          Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text('طلب #${o['number']}',style:const TextStyle(fontSize:19,fontWeight:FontWeight.w800)),
            Text(opsDate(o['date']),style:TextStyle(fontSize:11,color:scheme.onSurfaceVariant)),
          ])),
          Flexible(child:OpsTag(label:statusName(status),color:c)),
        ]),
        const SizedBox(height:10),
        if(busy)const LinearProgressIndicator(),
        if(!['cancelled','failed','refunded'].contains(status))Column(children:[
          Row(children:[
            for(final step in [0,1,2])Expanded(child:Container(height:4,margin:const EdgeInsets.symmetric(horizontal:2),decoration:BoxDecoration(color:(status=='completed'||step==0||step==1&&status=='processing')?cosmeticBlue:scheme.surfaceContainerHighest,borderRadius:BorderRadius.circular(3)))),
          ]),
          const SizedBox(height:5),
          const Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text('الاستلام',style:TextStyle(fontSize:11)),Text('التجهيز',style:TextStyle(fontSize:11)),Text('مكتمل',style:TextStyle(fontSize:11))]),
        ]),
        const SizedBox(height:10),
        Text('${items.length} صنف',style:TextStyle(fontWeight:FontWeight.w600,color:scheme.onSurfaceVariant)),
        for(final item in items)Padding(padding:const EdgeInsets.symmetric(vertical:6),child:Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text(text(item['name']),style:const TextStyle(fontWeight:FontWeight.w500)),Text('الكمية: ${item['qty']}',style:TextStyle(fontSize:12,color:scheme.onSurfaceVariant)),
            if(widget.manager&&active&&!locked&&integer(item['line_id'])>0)TextButton.icon(
              onPressed:busy?null:()=>propose(item),style:TextButton.styleFrom(padding:EdgeInsets.zero),
              icon:const Icon(Icons.swap_horiz,size:17),label:const Text('غير متوفر / بديل')),
          ])),
          Text(money(item['total']),style:const TextStyle(fontWeight:FontWeight.w600)),
        ])),
        const Divider(),
        Row(children:[const Expanded(child:Text('أجرة التوصيل')),Text(integer(o['shipping'])==0?'مجاني':money(o['shipping']))]),
        const SizedBox(height:8),
        Row(children:[const Expanded(child:Text('المبلغ الكلي',style:TextStyle(fontWeight:FontWeight.bold))),Text(money(o['total']),style:const TextStyle(color:cosmeticBlue,fontSize:21,fontWeight:FontWeight.w800))]),
        if(r!=null)replacementPanel(r),
        if(widget.manager||text(o['address']).isNotEmpty)...[
          const SizedBox(height:12),
          Container(padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:scheme.surfaceContainerHighest.withOpacity(.55),borderRadius:BorderRadius.circular(12)),
            child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              if(widget.manager)...[Text(text(o['name']),style:const TextStyle(fontWeight:FontWeight.bold)),const SizedBox(height:4),if(text(o['phone']).isNotEmpty)Text('الهاتف: ${o['phone']}')],
              Row(crossAxisAlignment:CrossAxisAlignment.start,children:[const Icon(Icons.location_on_outlined,size:19,color:cosmeticBlue),const SizedBox(width:6),Expanded(child:Text([o['region'],o['area'],o['address']].map(text).where((s)=>s.isNotEmpty).join(' / ')))]),
              if(widget.manager&&double.tryParse(text(o['lat']))!=null&&double.tryParse(text(o['lng']))!=null)TextButton.icon(onPressed:()=>opsLaunch(context,Uri.https('www.google.com','/maps/search/',{'api':'1','query':'${o['lat']},${o['lng']}'})),icon:const Icon(Icons.map_outlined),label:const Text('فتح موقع الزبون')),
            ])),
        ],
        const SizedBox(height:10),
        CosmeticContactActions(api:widget.api,visitor:integer(o['visitor_id']),phone:text(o['phone'])),
        if(widget.manager&&active&&!locked)Wrap(spacing:8,children:[
          for(final s in ['processing','on-hold','completed','cancelled'].where((x)=>x!=status))
            OutlinedButton(onPressed:busy?null:()async{
              if(await confirm('تغيير حالة الطلب','هل تريد تحويل الطلب إلى ${statusName(s)}؟')&&mounted)await mutate('/manager/orders/${o['id']}',{'status':s});
            },child:Text(statusName(s))),
        ]),
      ])),
    );
  }
}

class CosmeticReplacementPicker extends StatefulWidget{
  final Json order,line;
  const CosmeticReplacementPicker({super.key,required this.order,required this.line});
  @override State<CosmeticReplacementPicker> createState()=>_CosmeticReplacementPickerState();
}
class _CosmeticReplacementPickerState extends State<CosmeticReplacementPicker>{
  final q=TextEditingController(),reason=TextEditingController();
  final requestId=const Uuid().v4();
  List<Json> products=[];Json? chosen,staged;
  int page=1,pages=1;bool loading=false,sending=false;String? error;
  @override void initState(){super.initState();unawaited(load());}
  Future<void> load({bool more=false})async{
    if(loading)return;setState(()=>loading=true);
    try{
      final p=more?page+1:1,r=await CosmeticApi.manager.get('/manager/products',query:{'page':'$p',if(q.text.trim().isNotEmpty)'q':q.text.trim()});
      final available=<Json>[];
      for(final x in rows(r['items'])){
        if(x['status']!='publish'||x['available']!=true)continue;
        if(x['type']=='simple'&&integer(x['id'])!=integer(widget.line['product_id']))available.add(x);
        if(x['type']=='variable')for(final v in rows(x['variants'])){
          if(integer(v['id'])!=integer(widget.line['product_id']))available.add({...v,'name':'${x['name']} — ${v['name']}','image':x['image']});
        }
      }
      if(mounted)setState((){products=more?[...products,...available]:available;page=p;pages=integer(r['pages']);error=null;});
    }catch(e){if(mounted)setState(()=>error=opsError(e));}
    finally{if(mounted)setState(()=>loading=false);}
  }
  Future<void> submit()async{
    if(sending||chosen==null&&staged==null)return;
    staged??={'action':'propose','request_id':requestId,'line_id':integer(widget.line['line_id']),'replacement_product_id':integer(chosen!['id']),'reason':reason.text.trim()};
    setState(()=>sending=true);
    try{
      await CosmeticApi.manager.post('/orders/${widget.order['id']}/replacement',staged!);
      if(mounted)Navigator.pop(context,true);
    }on CosmeticError catch(e){
      if(mounted){if(['bad_replacement','reason_long','stock_changed','replacement_unsupported'].contains(e.code))setState(()=>staged=null);opsToast(context,e);}
    }catch(e){if(mounted)opsToast(context,e);}
    finally{if(mounted)setState(()=>sending=false);}
  }
  @override void dispose(){q.dispose();reason.dispose();super.dispose();}
  @override Widget build(BuildContext context)=>rtl(Scaffold(
    appBar:AppBar(title:const Text('اقتراح منتج بديل')),
    body:ListView(padding:const EdgeInsets.all(16),children:[
      Text('غير متوفر: ${widget.line['name']}',style:const TextStyle(fontWeight:FontWeight.bold,fontSize:18)),
      Text('الكمية: ${widget.line['qty']} • ${money(widget.line['total'])}'),
      const SizedBox(height:12),
      TextField(controller:q,enabled:staged==null,onSubmitted:(_)=>load(),decoration:InputDecoration(hintText:'ابحث عن البديل',suffixIcon:IconButton(onPressed:staged==null?()=>load():null,icon:const Icon(Icons.search)),border:const OutlineInputBorder())),
      if(loading)const LinearProgressIndicator(),
      if(error!=null)TextButton(onPressed:()=>load(),child:Text(error!)),
      for(final p in products)Card(child:ListTile(
        onTap:staged!=null?null:()=>setState(()=>chosen=p),
        leading:text(p['image']).isNotEmpty?ClipRRect(borderRadius:BorderRadius.circular(8),child:Image.network(text(p['image']),width:45,height:45,fit:BoxFit.cover,errorBuilder:(_,__,___)=>const Icon(Icons.spa))):const Icon(Icons.spa_outlined),
        title:Text(text(p['name'])),subtitle:Text(money(p['price'])),
        trailing:Icon(integer(chosen?['id'])==integer(p['id'])?Icons.check_circle:Icons.radio_button_unchecked,color:cosmeticBlue),
      )),
      if(!loading&&products.isEmpty)const Padding(padding:EdgeInsets.all(16),child:Text('لا توجد نتائج متاحة')),
      if(page<pages)TextButton(onPressed:loading||staged!=null?null:()=>load(more:true),child:const Text('عرض المزيد')),
      TextField(controller:reason,enabled:staged==null,maxLength:200,maxLines:3,decoration:const InputDecoration(labelText:'سبب الاستبدال أو ملاحظة للزبون',border:OutlineInputBorder())),
      if(chosen!=null)...[
        Text('البديل المختار: ${chosen!['name']}',style:const TextStyle(fontWeight:FontWeight.bold)),
        Text('المبلغ المقترح للطلب: ${money(integer(widget.order['total'])-integer(widget.line['total'])+integer(chosen!['price'])*integer(widget.line['qty']))}'),
        const Text('السعر النهائي يتحقق منه السيرفر؛ لن يتغير الطلب حتى الموافقة والاعتماد.'),
      ],
      if(staged!=null)const Text('إذا انقطع الاتصال أعد إرسال العرض نفسه؛ لا تنشئ عرضاً جديداً.'),
      FilledButton.icon(onPressed:sending||chosen==null&&staged==null?null:submit,icon:const Icon(Icons.send),label:Text(sending?'جاري الإرسال...':staged!=null?'إعادة إرسال نفس العرض':'إرسال البديل للزبون')),
    ]),
  ));
}
