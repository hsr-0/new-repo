import 'dart:async';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_callkit_incoming/flutter_callkit_incoming.dart';
import 'package:flutter/gestures.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart' show openAppSettings;
import '/app_state.dart';
import 'api.dart';
import 'communication.dart';
import 'cosmetic_page.dart';
import 'manager.dart';

Widget cosmeticArabic(BuildContext context, Widget child) => Localizations.override(
  context: context, locale: const Locale('ar'),
  child: Directionality(textDirection: TextDirection.rtl, child: child),
);

Future<bool> addLegacyCosmeticProduct(BuildContext context, {
  required dynamic product, required int quantity, String? parentName, bool showSummary=true,
}) async {
  try {
    if (product is! Map) throw CosmeticError('selection','اختر النوع واللون أولاً.',422);
    final p = asJson(product);
    final id = integer(p['id']);
    final price = double.tryParse(text(p['price']));
    if (id <= 0 || price == null || !price.isFinite || price < 0 || price.roundToDouble() != price) {
      throw CosmeticError('price','تعذر معرفة سعر هذا الاختيار.',422);
    }
    if (p['type'] == 'variable') throw CosmeticError('selection','اختر النوع واللون أولاً.',422);
    if (p['stock_status'] == 'outofstock' || p['purchasable'] == false) {
      throw CosmeticError('stock','هذا المنتج غير متوفر حالياً.',409);
    }
    final cart = CosmeticCart.instance;
    await cart.load();
    if (!context.mounted) return false;
    if (cart.pending != null) throw CosmeticError('pending','لديك طلب قيد التحقق. افتح السلة أولاً.',409);
    final before = integer(cart.items[id]?['qty']);
    if (quantity < 1 || quantity + before > 50 || (before == 0 && cart.items.length >= 40)) {
      throw CosmeticError('quantity','يمكن إضافة 50 قطعة من الاختيار و40 صنفاً للسلة.',422);
    }
    final opts = (p['attributes'] is List ? p['attributes'] as List : const [])
        .whereType<Map>().map((a) => text(a['option'])).where((s) => s.isNotEmpty).toList();
    final name = (parentName ?? text(p['name'])).trim();
    final title = [if(name.isNotEmpty) name, if(opts.isNotEmpty && (parentName != null || name.isEmpty)) opts.join(' / ')].join(' — ');
    final images = p['images'], single = p['image'];
    final image = single is Map ? text(single['src']) :
    images is List && images.isNotEmpty && images.first is Map ? text((images.first as Map)['src']) : text(single);
    cart.change({'id':id,'name':title.isEmpty?'منتج #$id':title,'price':price.round(),'image':image},quantity);
    if (integer(cart.items[id]?['qty']) != before + quantity) throw CosmeticError('cart','تعذرت الإضافة. حاول مجدداً.',409);
    FFAppState().update(() => FFAppState().cartCount = cart.count.toString());
    if (showSummary && context.mounted) await showLegacyCosmeticCartSummary(context);
    return true;
  } catch (e) {
    if(context.mounted) cosmeticToast(context,e);
    return false;
  }
}

/// Show a separate cart confirmation after the original product/variation sheet
/// closes. The count and subtotal are from the same guest basket, not a copy.
Future<void> showLegacyCosmeticCartSummary(BuildContext context)async{
  final cart=CosmeticCart.instance;
  if(!context.mounted||cart.count==0)return;
  final router=GoRouter.of(context);
  final go=await showModalBottomSheet<bool>(
    context:context,useSafeArea:true,isScrollControlled:true,
    shape:const RoundedRectangleBorder(borderRadius:BorderRadius.vertical(top:Radius.circular(22))),
    builder:(ctx)=>rtl(SafeArea(top:false,child:Padding(
      padding:const EdgeInsets.fromLTRB(16,10,16,16),
      child:Column(mainAxisSize:MainAxisSize.min,children:[
        Container(width:36,height:4,decoration:BoxDecoration(color:Colors.grey.shade300,borderRadius:BorderRadius.circular(4))),
        const SizedBox(height:18),
        const CircleAvatar(radius:25,backgroundColor:Color(0xffe9f7ee),child:Icon(Icons.check,color:Color(0xff16803d),size:28)),
        const SizedBox(height:10),
        const Text('تمت الإضافة إلى السلة',style:TextStyle(fontSize:19,fontWeight:FontWeight.bold)),
        const SizedBox(height:4),
        const Text('تابع التسوق أو أكمل طلبك الآن.'),
        const SizedBox(height:16),
        AnimatedBuilder(animation:cart,builder:(_,__)=>SizedBox(width:double.infinity,child:FilledButton(
          style:FilledButton.styleFrom(backgroundColor:cosmeticBlue,foregroundColor:Colors.white,minimumSize:const Size.fromHeight(54),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(12))),
          onPressed:cart.count==0?null:()=>Navigator.pop(ctx,true),
          child:Row(children:[
            Container(padding:const EdgeInsets.symmetric(horizontal:10,vertical:5),decoration:BoxDecoration(color:Colors.white24,borderRadius:BorderRadius.circular(8)),child:Text(cart.count.toString(),style:const TextStyle(fontWeight:FontWeight.bold))),
            const Expanded(child:Text('عرض السلة',textAlign:TextAlign.center,style:TextStyle(fontWeight:FontWeight.bold,fontSize:16))),
            Text(money(cart.subtotal),style:const TextStyle(fontWeight:FontWeight.bold)),
          ]),
        ))),
        TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('متابعة التسوق')),
      ]),
    ))),
  );
  if(go==true&&context.mounted)router.pushNamed('CartPage');
}

/// Match by attribute ID (or name for custom attributes), not array order.
/// An unspecified Woo option cannot be represented as an exact order line.
dynamic matchLegacyCosmeticVariation(List<dynamic> variations,List<dynamic> attributes,List<String> options){
  if(attributes.length!=options.length||options.any((v)=>v.trim().isEmpty))return null;
  String norm(dynamic v)=>text(v).trim().toLowerCase();
  bool sameAttribute(Map a,Map b){
    final ai=integer(a['id']),bi=integer(b['id']);
    if(ai>0&&bi>0)return ai==bi;
    return norm(a['name'])==norm(b['name'])&&norm(a['name']).isNotEmpty;
  }
  final matches=<Map>[];
  for(final v in variations.whereType<Map>()){
    if(v['attributes'] is! List||v['stock_status']=='outofstock'||v['purchasable']==false)continue;
    final va=(v['attributes'] as List).whereType<Map>().toList();
    if(va.length!=attributes.length)continue;
    bool matchesAll=true;
    for(int i=0;i<attributes.length;i++){
      final a=attributes[i];
      if(a is! Map||!va.any((b)=>sameAttribute(a,b)&&norm(b['option'])==norm(options[i]))){matchesAll=false;break;}
    }
    if(matchesAll&&integer(v['id'])>0)matches.add(v);
  }
  return matches.length==1?matches.single:null;
}

void trackLegacyCosmeticProduct() {
  unawaited(CosmeticApi.guest.event('product_view').then<void>((_){}).catchError((_){}));
}

// Initialize the cosmetic marketing preference once after notification
// permission is granted. A later explicit OFF is saved and never reset by
// opening the section, resuming the app or refreshing the FCM token.
const _legacyMarketingChoiceKey = 'bc108_guest_marketing_choice';
Future<void> _legacyGuestSyncQueue = Future<void>.value();

Future<Json> _syncLegacyCosmeticGuest({
  bool? consent,
  int? cartCount,
  String? event,
}) {
  // Serialize entry sync and the preference switch so a late automatic
  // registration cannot overwrite a more recent explicit user choice.
  final next = _legacyGuestSyncQueue.then<Json>((_) async {
    final api = CosmeticApi.guest;
    bool? marketing;
    if (consent != null) {
      // Persist before the network request so a failed update can be retried.
      await CosmeticApi.storage.write(
        key: _legacyMarketingChoiceKey,
        value: consent ? 'enabled' : 'disabled',
      );
      marketing = consent;
    } else {
      String? saved;
      try {
        saved = await CosmeticApi.storage.read(key: _legacyMarketingChoiceKey);
      } catch (_) {
        // Keep ordinary notification and VoIP registration independent of
        // preference storage failures. Do not assume consent in this case.
        return api.sync(cartCount: cartCount, event: event);
      }
      if (saved == 'enabled') {
        marketing = true;
      } else if (saved == 'disabled') {
        marketing = false;
      } else if (saved == null) {
        try {
          final settings = await FirebaseMessaging.instance.getNotificationSettings();
          if (settings.authorizationStatus == AuthorizationStatus.authorized) {
            await CosmeticApi.storage.write(
              key: _legacyMarketingChoiceKey,
              value: 'enabled',
            );
            marketing = true;
          }
        } catch (_) {
          // Retry initialization on a later visit; keep existing server state.
        }
      }
    }
    return api.sync(marketing: marketing, cartCount: cartCount, event: event);
  });
  _legacyGuestSyncQueue = next.then<void>((_) {}, onError: (Object _, StackTrace __) {});
  return next;
}

class CosmeticLegacyServices extends StatefulWidget {
  final Widget child;
  const CosmeticLegacyServices({super.key, required this.child});
  @override State<CosmeticLegacyServices> createState()=>_CosmeticLegacyServicesState();
}
class _CosmeticLegacyServicesState extends State<CosmeticLegacyServices> with WidgetsBindingObserver {
  final cart=CosmeticCart.instance, api=CosmeticApi.guest;
  StreamSubscription<String>? tokens;
  Timer? calls, registrationRetry;
  bool syncing=false, opened=false, checkingCall=false;
  int retries=0;
  @override void initState(){
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    cart.addListener(_cartChanged);
    WidgetsBinding.instance.addPostFrameCallback((_){if(mounted)unawaited(_sync());});
    tokens=FirebaseMessaging.instance.onTokenRefresh.listen((token){
      if(mounted){unawaited(api.registerToken(token).then<void>((_){}).catchError((_) {_scheduleRegistrationRetry();}));unawaited(_sync());}
    });
    calls=Timer.periodic(const Duration(seconds:6),(_){
      if(mounted&&ModalRoute.of(context)?.isCurrent==true&&WidgetsBinding.instance.lifecycleState==AppLifecycleState.resumed)unawaited(_checkCall());
    });
  }
  Future<void> _checkCall() async {if(checkingCall)return;checkingCall=true;try{await checkIncoming(context,api);}finally{checkingCall=false;}}
  void _cartChanged(){if(mounted&&FFAppState().cartCount!=cart.count.toString())FFAppState().update(()=>FFAppState().cartCount=cart.count.toString());}
  void _scheduleRegistrationRetry(){if(!mounted||retries>=2)return;retries++;registrationRetry?.cancel();registrationRetry=Timer(const Duration(seconds:12),(){if(mounted&&WidgetsBinding.instance.lifecycleState==AppLifecycleState.resumed)unawaited(_sync());});}
  Future<void> _sync()async{
    if(!mounted||syncing)return;
    syncing=true;
    try{
      bool ask=false;
      try{
        final p=await FirebaseMessaging.instance.getNotificationSettings();
        ask=p.authorizationStatus==AuthorizationStatus.notDetermined;
      }catch(_){}
      // Ask the OS even if the server or secure storage is temporarily down.
      if(ask){
        try{await FirebaseMessaging.instance.requestPermission(alert:true,badge:true,sound:true);}catch(_){}
      }
      try{await cart.load();_cartChanged();}catch(_){}
      if(!mounted)return;
      final result=await _syncLegacyCosmeticGuest(cartCount:cart.loaded?cart.count:null,event:!opened?'section_open':null);
      opened=true;
      if(mounted&&(result['voip_registered']==false||(result['notification_permitted']==true&&result['token_registered']!=true))){
        _scheduleRegistrationRetry();
      }else if(result['token_registered']==true){
        registrationRetry?.cancel();retries=0;
      }
    }catch(_){_scheduleRegistrationRetry();}finally{syncing=false;}
  }
  @override void didChangeAppLifecycleState(AppLifecycleState s){
    if(s==AppLifecycleState.resumed&&mounted&&ModalRoute.of(context)?.isCurrent==true){retries=0;unawaited(_sync());}
  }
  @override void dispose(){cart.removeListener(_cartChanged);WidgetsBinding.instance.removeObserver(this);tokens?.cancel();calls?.cancel();registrationRetry?.cancel();super.dispose();}
  @override Widget build(BuildContext context)=>cosmeticArabic(context,widget.child);
}

class CosmeticHomeActions extends StatelessWidget{
  const CosmeticHomeActions({super.key});
  @override Widget build(BuildContext context)=>Padding(
    padding:const EdgeInsets.fromLTRB(12,0,12,8),
    child:Row(children:[
      Expanded(child:OutlinedButton.icon(
          onPressed:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>CosmeticChat(api:CosmeticApi.guest))),
          icon:const Icon(Icons.chat_bubble_outline,size:18),
          label:const Text('خبيرة العناية',maxLines:1,overflow:TextOverflow.ellipsis))),
      const SizedBox(width:4),
      IconButton(tooltip:'طلباتي',onPressed:()=>context.pushNamed('MyOrdersPage'),icon:const Icon(Icons.receipt_long_outlined)),
      IconButton(tooltip:'الإشعارات',onPressed:()=>showModalBottomSheet<void>(context:context,builder:(_)=>rtl(const _NotificationPreferences())),icon:const Icon(Icons.notifications_outlined)),
      const CosmeticManagerAccess(),
    ]),
  );
}
class _NotificationPreferences extends StatefulWidget{
  const _NotificationPreferences();
  @override State<_NotificationPreferences> createState()=>_NotificationPreferencesState();
}
class _NotificationPreferencesState extends State<_NotificationPreferences>{
  bool? marketing;
  bool busy=true,registered=false,serverError=false,voipRegistered=false;bool? fullScreenAllowed;
  AuthorizationStatus? permission;
  @override void initState(){super.initState();unawaited(_load());}
  Future<void> _load({bool? consent,bool ask=false})async{
    if(mounted)setState(()=>busy=true);
    try{
      final f=FirebaseMessaging.instance;
      final p=ask?await f.requestPermission(alert:true,badge:true,sound:true):await f.getNotificationSettings();
      if(mounted)setState(()=>permission=p.authorizationStatus);
    }catch(_){}
    try{
      final r=await _syncLegacyCosmeticGuest(consent:consent,cartCount:CosmeticCart.instance.loaded?CosmeticCart.instance.count:null);
      if(mounted)setState((){marketing=r['marketing']==true;registered=r['token_registered']==true;voipRegistered=r['voip_registered']==true;serverError=false;});
      if(!kIsWeb&&defaultTargetPlatform==TargetPlatform.android){try{final allowed=await FlutterCallkitIncoming.canUseFullScreenIntent();if(mounted)setState(()=>fullScreenAllowed=allowed==true);}catch(_){}}
    }catch(_){if(mounted)setState(()=>serverError=true);}
    finally{if(mounted)setState(()=>busy=false);}
  }
  @override Widget build(BuildContext context){
    final allowed=permission==AuthorizationStatus.authorized||permission==AuthorizationStatus.provisional;
    final denied=permission==AuthorizationStatus.denied;
    return SafeArea(child:Padding(padding:const EdgeInsets.all(16),child:Column(mainAxisSize:MainAxisSize.min,children:[
      const Text('إشعارات الكوزمتك',style:TextStyle(fontSize:20,fontWeight:FontWeight.bold)),
      ListTile(leading:Icon(allowed?Icons.notifications_active_outlined:Icons.notifications_outlined,color:allowed?Colors.green:null),
          title:Text(allowed?'إشعارات الهاتف مفعّلة':denied?'إشعارات الهاتف غير مسموحة':'إشعارات الطلب والمحادثة'),
          subtitle:Text(allowed?(registered?'جهازك مسجل لاستقبال التنبيهات':serverError?'نعيد محاولة الاتصال بالخدمة.':'جاري تسجيل الجهاز تلقائياً'):'تعمل التنبيهات تلقائياً بعد السماح بها من الهاتف.')),
      if(busy)const LinearProgressIndicator(),
      if(denied)TextButton.icon(onPressed:()=>openAppSettings(),icon:const Icon(Icons.settings_outlined),label:const Text('فتح إعدادات الهاتف')),
      if(!allowed&&!denied)TextButton.icon(onPressed:busy?null:()=>_load(ask:true),icon:const Icon(Icons.notifications_active),label:const Text('السماح بالإشعارات')),
      if(serverError||allowed&&!registered)TextButton.icon(onPressed:busy?null:()=>_load(),icon:const Icon(Icons.refresh),label:const Text('إعادة المحاولة')),
      if(!kIsWeb&&defaultTargetPlatform==TargetPlatform.iOS)ListTile(leading:Icon(Icons.phone_in_talk_outlined,color:voipRegistered?Colors.green:null),title:Text(voipRegistered?'جهازك مسجل للمكالمات':'جاري تهيئة استقبال المكالمات'),subtitle:const Text('الرنين والرد من شاشة القفل وفق إعدادات الهاتف.')),
      if(!kIsWeb&&defaultTargetPlatform==TargetPlatform.android&&fullScreenAllowed==false)TextButton.icon(onPressed:()async{try{await FlutterCallkitIncoming.requestFullIntentPermission();}catch(_){}if(mounted)await _load();},icon:const Icon(Icons.phone_in_talk_outlined),label:const Text('السماح بشاشة الاتصال')),
      const Divider(),
      SwitchListTile(title:const Text('العروض والنصائح والتذكيرات'),subtitle:const Text('تُفعّل تلقائياً بعد السماح بإشعارات الهاتف، ويمكنك إيقافها في أي وقت.'),value:marketing??false,onChanged:busy||marketing==null?null:(v)=>_load(consent:v)),
    ])));
  }
}

class CosmeticManagerAccess extends StatefulWidget{
  const CosmeticManagerAccess({super.key});
  @override State<CosmeticManagerAccess> createState()=>_CosmeticManagerAccessState();
}
class _CosmeticManagerAccessState extends State<CosmeticManagerAccess>{
  Timer? hold;int? pointer;Offset? origin;bool opened=false,moving=false,busy=false;
  Future<void> _open({required bool deliberate})async{
    if(!mounted||busy)return;busy=true;
    try{
      if(!deliberate){
        final saved=await CosmeticApi.storage.read(key:CosmeticApi.manager.key);
        if(!mounted)return;
        if(saved==null||!await CosmeticApi.manager.restoreManager())return;
      }
      if(mounted)await Navigator.of(context).push(MaterialPageRoute(builder:(_)=>const CosmeticManagerEntry()));
    }catch(_){/* Ordinary taps are intentionally silent. */}finally{busy=false;}
  }
  void _down(PointerDownEvent e){
    if(pointer!=null||busy)return;pointer=e.pointer;origin=e.position;opened=false;moving=false;hold?.cancel();
    hold=Timer(const Duration(seconds:3),(){if(mounted&&pointer!=null&&!moving){opened=true;pointer=null;unawaited(_open(deliberate:true));}});
  }
  void _move(PointerMoveEvent e){if(pointer==e.pointer&&origin!=null&&(e.position-origin!).distance>14){moving=true;hold?.cancel();}}
  void _up(PointerUpEvent e){if(pointer!=e.pointer)return;hold?.cancel();pointer=null;if(!opened&&!moving)unawaited(_open(deliberate:false));}
  void _cancel(PointerCancelEvent e){if(pointer==e.pointer){hold?.cancel();pointer=null;}}
  @override void dispose(){hold?.cancel();super.dispose();}
  @override Widget build(BuildContext context)=>Semantics(
      button:true,label:'إدارة الكوزمتك',onTap:()=>_open(deliberate:false),
      child:Listener(behavior:HitTestBehavior.opaque,onPointerDown:_down,onPointerMove:_move,onPointerUp:_up,onPointerCancel:_cancel,
          child:const SizedBox(width:48,height:48,child:Icon(Icons.admin_panel_settings_outlined))));
}

class LegacyCosmeticCartPane extends StatefulWidget{
  final VoidCallback onOrdered;
  const LegacyCosmeticCartPane({super.key,required this.onOrdered});
  @override State<LegacyCosmeticCartPane> createState()=>_LegacyCosmeticCartPaneState();
}
class _LegacyCosmeticCartPaneState extends State<LegacyCosmeticCartPane>{
  final cart=CosmeticCart.instance;Json? config;bool loading=true;
  @override void initState(){super.initState();unawaited(load());}
  Future<void> load()async{
    if(mounted)setState(()=>loading=true);
    try{await cart.load();final c=await CosmeticApi.guest.get('/config',public:true);if(mounted)setState(()=>config=c);}
    catch(e){if(mounted)cosmeticToast(context,e);}finally{if(mounted)setState(()=>loading=false);}
  }
  @override Widget build(BuildContext context)=>rtl(Column(children:[
    if(loading)const LinearProgressIndicator(),
    if(config==null&&!loading)TextButton(onPressed:load,child:const Text('إعادة جلب إعدادات التوصيل')),
    Expanded(child:AnimatedBuilder(animation:cart,builder:(_,__)=>CosmeticCartPage(cart:cart,config:config??const <String,dynamic>{},onOrdered:widget.onOrdered,checkoutReady:config!=null))),
  ]));
}
class LegacyCosmeticCartScreen extends StatelessWidget{
  const LegacyCosmeticCartScreen({super.key});
  @override Widget build(BuildContext context)=>rtl(Scaffold(appBar:AppBar(title:const Text('سلة التسوق')),
      body:LegacyCosmeticCartPane(onOrdered:(){if(context.mounted)context.pushReplacementNamed('MyOrdersPage');})));
}
class LegacyCosmeticOrdersScreen extends StatelessWidget{
  const LegacyCosmeticOrdersScreen({super.key});
  @override Widget build(BuildContext context)=>rtl(Scaffold(appBar:AppBar(title:const Text('طلباتي')),body:CosmeticOrders(api:CosmeticApi.guest,manager:false)));
}
class LegacyCosmeticIncomingScreen extends StatefulWidget{
  final int callId;const LegacyCosmeticIncomingScreen({super.key,required this.callId});
  @override State<LegacyCosmeticIncomingScreen> createState()=>_LegacyCosmeticIncomingScreenState();
}
class _LegacyCosmeticIncomingScreenState extends State<LegacyCosmeticIncomingScreen>{
  @override void initState(){super.initState();WidgetsBinding.instance.addPostFrameCallback((_){if(mounted)unawaited(checkIncoming(context,CosmeticApi.guest,callId:widget.callId));});}
  @override Widget build(BuildContext context)=>rtl(Scaffold(appBar:AppBar(title:const Text('اتصال خبيرة العناية')),body:Center(child:OutlinedButton(onPressed:()=>checkIncoming(context,CosmeticApi.guest,callId:widget.callId),child:const Text('عرض الاتصال الوارد')))));
}
