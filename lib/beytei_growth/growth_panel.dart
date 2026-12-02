import 'dart:async';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'growth_tracking.dart';

/// Inline, not a blocking welcome dialog. Existing users may decline freely.
class BeyteiGrowthTile extends StatelessWidget {
  const BeyteiGrowthTile({super.key});
  @override Widget build(BuildContext context){
    if(!BeyteiGrowth.enabled)return const SizedBox.shrink();
    final g=BeyteiGrowth.instance;
    return ValueListenableBuilder<int>(
      valueListenable:g.changes,
      builder:(context,_,child){
        if(!g.customerReady)return const SizedBox.shrink();
        return Card(
          margin:const EdgeInsets.fromLTRB(16,4,16,8),
          child:ListTile(
            leading:Icon(Icons.card_giftcard,color:Theme.of(context).primaryColor),
            title:const Text('دعوة صديق والمكافآت'),
            subtitle:const Text('شارك رابطك وتحكم بتفضيلات التسويق'),
            trailing:const Icon(Icons.chevron_left),
            onTap:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>const BeyteiGrowthScreen())),
          ),
        );
      },
    );
  }
}

class BeyteiGrowthScreen extends StatefulWidget {
  const BeyteiGrowthScreen({super.key});
  @override State<BeyteiGrowthScreen> createState()=>_BeyteiGrowthScreenState();
}
class _BeyteiGrowthScreenState extends State<BeyteiGrowthScreen>{
  final g=BeyteiGrowth.instance;
  final code=TextEditingController();
  Map<String,dynamic>? data;
  bool busy=false;
  @override void initState(){super.initState();unawaited(refresh());}
  @override void dispose(){code.dispose();super.dispose();}
  Future<void> refresh()async{
    if(!g.analytics)return;
    final result=await g.account();
    if(mounted)setState(()=>data=result);
  }
  Future<void> consent(bool analytics,bool marketing)async{
    if(busy)return;
    setState(()=>busy=true);
    final ok=await g.setConsent(analytics:analytics,marketing:marketing);
    if(!mounted)return;
    setState((){busy=false;if(!analytics)data=null;});
    if(!ok)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تعذر حفظ التفضيلات، حاول لاحقاً.')));
    if(analytics)unawaited(refresh());
  }
  String? get link{
    final value=data?['invite_url']?.toString();
    final uri=value==null?null:Uri.tryParse(value);
    if(uri!=null&&uri.scheme=='https'&&uri.host=='de.beytei.com'&&uri.path.startsWith('/growth/r/'))return value;
    return null;
  }
  Future<void> share(bool whatsapp)async{
    final url=link;if(url==null)return;
    final text='جرب منصة بيتي، رابط دعوتي: $url';
    try{
      if(whatsapp){
        final ok=await launchUrl(Uri.https('wa.me','/',{'text':text}),mode:LaunchMode.externalApplication);
        if(!ok)await Share.share(text);
      }else{await Share.share(text);}
    }catch(_){}
  }
  Future<void> claim()async{
    if(busy||!g.analytics)return;
    setState(()=>busy=true);
    final result=await g.claim(code.text.trim());
    if(!mounted)return;
    setState(()=>busy=false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(result?['success']==true?'تم تسجيل الرمز':'تعذر تسجيل الرمز. تأكد من المنطقة والرمز أو حاول لاحقاً.')));
    if(result?['success']==true){code.clear();unawaited(refresh());}
  }
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('دعوة صديق والمكافآت'),actions:[IconButton(onPressed:refresh,icon:const Icon(Icons.refresh))]),
    body:ValueListenableBuilder<int>(valueListenable:g.changes,builder:(context,_,child)=>ListView(
      padding:const EdgeInsets.all(16),children:[
        const Text('شارك منصة بيتي مع أصدقائك',style:TextStyle(fontSize:20,fontWeight:FontWeight.bold)),
        const SizedBox(height:8),
        const Text('نسجل النشاط داخل التطبيق لتحسين التجربة وقياس الحملات عند موافقتك. لا نطلب تسجيل دخول أو رقم هاتف جديد. يمكنك إيقاف التسويق في أي وقت.'),
        SwitchListTile(value:g.analytics,onChanged:busy?null:(v)=>consent(v,v&&g.marketing),title:const Text('الموافقة على تحليلات الاستخدام')),
        SwitchListTile(value:g.marketing,onChanged:busy||!g.analytics?null:(v)=>consent(true,v),title:const Text('الإشعارات التسويقية والعروض')),
        if(g.analytics)...[
          const Divider(),
          if(data==null)const Text('اضغط تحديث بعد الاتصال بالسيرفر. لا تؤثر هذه الخدمة على الطلبات.'),
          if(data!=null)...[
            Text('مرات فتح رابطك: ${data?['link_clicks']??0}'),
            Text('دعوات مسجلة: ${data?['claimed']??0}'),
            Text('بانتظار مراجعة الإدارة: ${data?['review']??0}'),
            Text('دعوات معتمدة: ${data?['approved']??0}'),
            Text('مكافآت محجوزة غير قابلة للصرف: ${data?['pending_credit_iqd']??0} د.ع'),
            Text('رصيد قابل للاستخدام: ${data?['spendable_iqd']??0} د.ع'),
          ],
          if(link!=null)...[
            SelectableText(link!,textDirection:TextDirection.ltr),
            const SizedBox(height:8),
            FilledButton.icon(onPressed:()=>share(true),icon:const Icon(Icons.share),label:const Text('مشاركة عبر واتساب')),
            OutlinedButton(onPressed:()=>share(false),child:const Text('مشاركة الرابط')),
          ],
          const SizedBox(height:16),
          TextField(controller:code,decoration:const InputDecoration(labelText:'رمز الحملة أو الدعوة',border:OutlineInputBorder()),textDirection:TextDirection.ltr,maxLength:64),
          FilledButton(onPressed:busy?null:claim,child:const Text('تسجيل الرمز')),
          const Text('الدعوة تخضع للتحقق من أول طلب مستلم وموافقة الإدارة. لا يُمنح خصم لمجرد فتح الرابط أو تثبيت التطبيق. صرف المكافآت غير مفعل في النسخة التجريبية.'),
        ],
      ],
    )),
  );
}
