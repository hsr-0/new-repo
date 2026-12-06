import 'dart:async';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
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
  required dynamic product, required int quantity, String? parentName,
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
    if (context.mounted) {
      final router = GoRouter.of(context);
      ScaffoldMessenger.of(context)..hideCurrentSnackBar()..showSnackBar(SnackBar(
        content: const Text('تمت إضافة المنتج إلى السلة'),
        action: SnackBarAction(label:'عرض السلة',onPressed:()=>router.pushNamed('CartPage')),
      ));
    }
    return true;
  } catch (e) {
    if(context.mounted) cosmeticToast(context,e);
    return false;
  }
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
      if(mounted)unawaited(_sync());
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
      await cart.load();_cartChanged();if(!mounted)return;
      final prefs=await SharedPreferences.getInstance();bool ask=false;
      if(!opened&&!(prefs.getBool('bc1_notifications_prompted')??false)){
        final status=await FirebaseMessaging.instance.getNotificationSettings();
        ask=status.authorizationStatus==AuthorizationStatus.notDetermined;
        await prefs.setBool('bc1_notifications_prompted',true);
      }
      if(!mounted)return;
      final result=await api.sync(ask:ask,cartCount:cart.count,event:!opened?'section_open':null);
      opened=true;
      if(mounted&&result['token_registered']!=true&&retries<2){
        final permission=await FirebaseMessaging.instance.getNotificationSettings();
        if(mounted&&(permission.authorizationStatus==AuthorizationStatus.authorized||permission.authorizationStatus==AuthorizationStatus.provisional)){
          _scheduleRegistrationRetry();
        }
      }else if(result['token_registered']==true){registrationRetry?.cancel();}
    }catch(_){_scheduleRegistrationRetry();}finally{syncing=false;}
  }
  @override void didChangeAppLifecycleState(AppLifecycleState s){
    if(s==AppLifecycleState.resumed&&mounted&&ModalRoute.of(context)?.isCurrent==true)unawaited(_sync());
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
  bool marketing=false,busy=true;
  @override void initState(){super.initState();unawaited(_load());}
  Future<void> _load()async{try{final r=await CosmeticApi.guest.sync(cartCount:CosmeticCart.instance.count);if(mounted)setState(()=>marketing=r['marketing']==true);}catch(e){if(mounted)cosmeticToast(context,e);}finally{if(mounted)setState(()=>busy=false);}}
  Future<void> _save({bool? consent,bool ask=false})async{
    if(busy)return;setState(()=>busy=true);
    try{final r=await CosmeticApi.guest.sync(marketing:consent,ask:ask,cartCount:CosmeticCart.instance.count);if(mounted)setState(()=>marketing=r['marketing']==true);}
    catch(e){if(mounted)cosmeticToast(context,e);}finally{if(mounted)setState(()=>busy=false);}
  }
  @override Widget build(BuildContext context)=>SafeArea(child:Padding(padding:const EdgeInsets.all(16),child:Column(mainAxisSize:MainAxisSize.min,children:[
    const Text('إشعارات الكوزمتك',style:TextStyle(fontSize:20,fontWeight:FontWeight.bold)),
    const Text('إشعارات الطلبات والمحادثات مهمة. العروض ونصائح العناية والتذكيرات اختيارية.'),
    if(busy)const LinearProgressIndicator(),
    SwitchListTile(title:const Text('العروض والنصائح والتذكيرات'),value:marketing,onChanged:busy?null:(v)=>_save(consent:v,ask:v)),
    TextButton.icon(onPressed:busy?null:()=>_save(ask:true),icon:const Icon(Icons.notifications_active_outlined),label:const Text('تفعيل إشعارات الطلب والمحادثة')),
    const Text('إذا سبق رفض الإذن، يمكنك السماح بالإشعارات من إعدادات الهاتف.'),
  ])));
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
        if(saved==null||!await CosmeticApi.manager.restoreManager()){
          if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('اضغط مطولاً لمدة 3 ثوانٍ لدخول الإدارة')));
          return;
        }
      }
      if(mounted)await Navigator.of(context).push(MaterialPageRoute(builder:(_)=>const CosmeticManagerEntry()));
    }catch(_){if(mounted)cosmeticToast(context,'تعذر فتح الإدارة');}finally{busy=false;}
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
    button:true,label:'إدارة الكوزمتك، اضغط لمدة ثلاث ثوانٍ لتسجيل الدخول',onTap:()=>_open(deliberate:false),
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
