import 'dart:async';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'growth_tracking.dart';

/// Compact optional offer card. No startup dialog, network call in build,
/// or gate on navigation, menus, cart, or checkout.
class BeyteiGrowthTile extends StatelessWidget {
  const BeyteiGrowthTile({super.key});

  static const _blue = Color(0xFF0369A1);
  static const _disclosure =
      'نستخدم معرّفات التطبيق ونشاط الفتح والتصفح والسلة والطلبات على سيرفر بيتي لقياس الاستخدام وتخصيص العروض والإشعارات.';

  Future<void> _choose(BuildContext context, bool analytics, bool marketing) async {
    final ok=await BeyteiGrowth.instance.setConsent(analytics:analytics,marketing:marketing);
    if(!ok&&context.mounted){
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(const SnackBar(
        content:Text('تعذر حفظ التفضيلات، تقدر تكمل استخدام التطبيق.'),
      ));
    }
  }

  Future<void> _showPrivacy(BuildContext context) async {
    final choice=await showModalBottomSheet<int>(
      context:context,
      isScrollControlled:true,
      useSafeArea:true,
      builder:(sheetContext)=>Directionality(
        textDirection:TextDirection.rtl,
        child:SafeArea(
          top:false,
          child:SingleChildScrollView(
            padding:const EdgeInsets.fromLTRB(20,20,20,12),
            child:Column(
              mainAxisSize:MainAxisSize.min,
              crossAxisAlignment:CrossAxisAlignment.stretch,
              children:[
                Row(children:[
                  const Expanded(child:Text('تفاصيل البيانات والخصوصية',
                    style:TextStyle(fontSize:19,fontWeight:FontWeight.bold))),
                  IconButton(
                    tooltip:'إغلاق',
                    onPressed:()=>Navigator.of(sheetContext).pop(),
                    icon:const Icon(Icons.close),
                  ),
                ]),
                const SizedBox(height:8),
                const Text(_disclosure),
                const SizedBox(height:10),
                const Text('تتضمن التحليلات معرف الحساب والتثبيت، المنطقة المختارة، المطاعم والمنتجات التي تتصفحها، تغييرات السلة وربط الطلبات المؤكدة. على Android نستخدم معرّفاً خاصاً بنطاق التطبيق للتحقق من إساءة استخدام الدعوات.'),
                const SizedBox(height:10),
                const Text('عند تفعيل العروض، نستخدم توكن الإشعارات لإرسال العروض والتذكيرات حسب نشاطك، بشرط توفر إذن الإشعارات. لا نطلب إذن موقع جديد أو تسجيل دخول برقم الهاتف لهذه الميزة.'),
                const SizedBox(height:10),
                const Text('الاختيار اختياري بالكامل. تستطيع التصفح والطلب في كل الحالات، وتغيير تفضيلاتك لاحقاً من دعوة صديق والمكافآت.'),
                const SizedBox(height:16),
                FilledButton(
                  style:FilledButton.styleFrom(backgroundColor:_blue,foregroundColor:Colors.white),
                  onPressed:()=>Navigator.of(sheetContext).pop(1),
                  child:const Text('تفعيل العروض والتحليلات'),
                ),
                OutlinedButton(
                  onPressed:()=>Navigator.of(sheetContext).pop(2),
                  child:const Text('التحليلات فقط'),
                ),
                TextButton(
                  onPressed:()=>Navigator.of(sheetContext).pop(0),
                  child:const Text('ليس الآن'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if(!context.mounted||choice==null)return;
    if(choice==1)await _choose(context,true,true);
    if(choice==2)await _choose(context,true,false);
    if(choice==0)await _choose(context,false,false);
  }

  @override Widget build(BuildContext context){
    if(!BeyteiGrowth.enabled)return const SizedBox.shrink();
    final g=BeyteiGrowth.instance;
    final dark=Theme.of(context).brightness==Brightness.dark;
    final surface=dark?const Color(0xFF102B3D):const Color(0xFFEAF7FF);
    final border=dark?const Color(0xFF27516B):const Color(0xFFBCE4FA);
    final accent=dark?const Color(0xFF7DD3FC):const Color(0xFF075985);
    final ink=dark?const Color(0xFFE0F2FE):const Color(0xFF173B50);
    final shape=RoundedRectangleBorder(
      borderRadius:BorderRadius.circular(16),
      side:BorderSide(color:border),
    );
    return ValueListenableBuilder<int>(
      valueListenable:g.changes,
      builder:(context,_,child){
        if(!g.customerReady)return const SizedBox.shrink();
        if(!g.preferenceChosen){
          return Card(
            elevation:0,
            color:surface,
            surfaceTintColor:Colors.transparent,
            shape:shape,
            margin:const EdgeInsets.fromLTRB(16,4,16,8),
            child:Directionality(
              textDirection:TextDirection.rtl,
              child:Padding(
                padding:const EdgeInsets.fromLTRB(12,12,12,4),
                child:Column(
                  crossAxisAlignment:CrossAxisAlignment.stretch,
                  children:[
                    Row(
                      crossAxisAlignment:CrossAxisAlignment.start,
                      children:[
                        Container(
                          width:42,height:42,
                          decoration:BoxDecoration(
                            color:dark?const Color(0xFF16425C):const Color(0xFFD7F0FF),
                            borderRadius:BorderRadius.circular(12),
                          ),
                          child:Icon(Icons.card_giftcard_rounded,color:accent,size:24),
                        ),
                        const SizedBox(width:10),
                        Expanded(child:Column(
                          crossAxisAlignment:CrossAxisAlignment.start,
                          children:[
                            Text('عروض ومكافآت منصة بيتي',
                              style:TextStyle(color:accent,fontSize:15,fontWeight:FontWeight.w700)),
                            const SizedBox(height:3),
                            Text('فعّل تخصيص العروض حسب نشاطك داخل التطبيق.',
                              style:TextStyle(color:ink,fontSize:13)),
                          ],
                        )),
                      ],
                    ),
                    const SizedBox(height:8),
                    Text(_disclosure,style:TextStyle(color:ink,fontSize:12,height:1.4)),
                    const SizedBox(height:8),
                    FilledButton(
                      style:FilledButton.styleFrom(
                        backgroundColor:_blue,foregroundColor:Colors.white,
                        shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(10)),
                        minimumSize:const Size(0,44),
                      ),
                      onPressed:g.savingPreference?null:()=>unawaited(_choose(context,true,true)),
                      child:const Text('تفعيل العروض والتحليلات'),
                    ),
                    Wrap(
                      alignment:WrapAlignment.spaceBetween,
                      crossAxisAlignment:WrapCrossAlignment.center,
                      children:[
                        TextButton(
                          style:TextButton.styleFrom(foregroundColor:accent),
                          onPressed:g.savingPreference?null:()=>unawaited(_showPrivacy(context)),
                          child:const Text('تفاصيل البيانات والخصوصية',style:TextStyle(fontSize:12)),
                        ),
                        TextButton(
                          style:TextButton.styleFrom(foregroundColor:ink),
                          onPressed:g.savingPreference?null:()=>unawaited(_choose(context,false,false)),
                          child:const Text('ليس الآن',style:TextStyle(fontSize:12)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        }
        return Card(
          elevation:0,
          color:surface,
          surfaceTintColor:Colors.transparent,
          shape:shape,
          margin:const EdgeInsets.fromLTRB(16,4,16,8),
          child:Directionality(
            textDirection:TextDirection.rtl,
            child:ListTile(
              leading:Icon(Icons.card_giftcard_rounded,color:accent),
              title:Text('دعوة صديق والمكافآت',style:TextStyle(color:accent,fontWeight:FontWeight.w700)),
              subtitle:Text('شارك رابطك وتحكم بتفضيلات التسويق',style:TextStyle(color:ink,fontSize:12)),
              trailing:Icon(Icons.chevron_left,color:accent),
              onTap:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>const BeyteiGrowthScreen())),
            ),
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
  String? _lastInviteCode;
  @override void initState(){
    super.initState();
    _lastInviteCode=g.inviteCode;
    g.changes.addListener(_growthChanged);
    unawaited(refresh());
  }
  void _growthChanged(){
    // Load account once the initial sync has actually created the profile.
    // Do not issue account requests for each telemetry batch.
    final value=g.inviteCode;
    if(value!=_lastInviteCode){
      _lastInviteCode=value;
      if(value!=null&&g.analytics)unawaited(refresh());
      else if(mounted)setState(()=>data=null);
    }
  }
  @override void dispose(){
    g.changes.removeListener(_growthChanged);
    code.dispose();
    super.dispose();
  }
  Future<void> refresh()async{
    if(!g.analytics)return;
    final result=await g.account();
    if(mounted&&g.analytics)setState(()=>data=result);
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
        const Text('نستخدم معرّفات التطبيق وأحداث الفتح والمطاعم والمنتجات والسلة والطلبات لقياس الاستخدام والحملات. نستخدم معرّف Android للتحقق من الدعوات، ونرسل العروض إذا فعّلتها وكان إذن الإشعارات متاحاً. التصفح والطلب لا يتوقفان إذا عطّلت التحليلات.'),
        SwitchListTile(value:g.analytics,onChanged:busy||g.savingPreference?null:(v)=>consent(v,v&&g.marketing),title:const Text('تحليلات الاستخدام (اختياري)')),
        SwitchListTile(value:g.marketing,onChanged:busy||g.savingPreference||!g.analytics?null:(v)=>consent(true,v),title:const Text('الإشعارات التسويقية والعروض')),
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
