import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

/// First-party, consent-based telemetry. Never awaited by navigation, menu,
/// cart, location or checkout. No advertising ID, phone registration or GPS.
class BeyteiGrowth with WidgetsBindingObserver {
  BeyteiGrowth._();
  static final instance = BeyteiGrowth._();
  static const enabled = bool.fromEnvironment('BEYTEI_GROWTH_PILOT', defaultValue: false);
  static const _base = 'https://de.beytei.com/api/beytei/growth/v1';
  static const _uuid = Uuid();
  static const _secure = FlutterSecureStorage();
  static const _native = MethodChannel('beytei/growth');
  static const _types = <String>{
    'app_open','app_background','area_selected','restaurant_view','product_view',
    'cart_updated','cart_snapshot_saved','cart_cleared','checkout_started','order_submitted_hint',
    'notification_open','referral_open','order_submit_started',
  };
  final changes = ValueNotifier<int>(0);
  final List<Map<String,dynamic>> _events = [];
  final Map<String,String> _orders = {};
  SharedPreferences? _prefs;
  String? _uid, _install, _token, _inviteCode, _pendingCode, _androidScope;
  bool _started=false, _busy=false, _dirty=false, _analytics=false, _marketing=false;
  bool _fetchingPush=false, _readingReferrer=false, _consentBusy=false;
  int _revision=0, _generation=0, _version=0, _failures=0;
  DateTime? _lastOpen;
  Timer? _timer;
  bool get ready => _uid!=null && _install!=null && _prefs!=null;
  bool get analytics => _analytics;
  bool get marketing => _marketing;
  bool get customerReady => ready && !_staff;
  bool get _staff => const {'leader','owner','driver','restaurant','manager','admin','team_leader'}.contains(_prefs?.getString('user_role'));
  String get _key => 'beytei_growth_consent_${_uid ?? ""}';
  int? get _area => _prefs?.getInt('selectedAreaId');
  String? get inviteCode => _inviteCode;
  void _changed(){changes.value++;}
  void _mark(){_dirty=true;_version++;}

  void start(){
    if(!enabled||_started||!(Platform.isAndroid||Platform.isIOS))return;
    _started=true;
    unawaited(_init());
  }
  Future<void> _init() async {
    try{
      _prefs=await SharedPreferences.getInstance();
      // App-scoped random ID in secure storage: not a guaranteed hardware ID.
      try{
        _install=await _secure.read(key:'beytei_growth_install_v1');
        if(_install==null){
          _install=_uuid.v4();
          await _secure.write(key:'beytei_growth_install_v1',value:_install);
        }
      }catch(_){
        _install=_prefs!.getString('beytei_growth_install_fallback')??_uuid.v4();
        await _prefs!.setString('beytei_growth_install_fallback',_install!);
      }
      WidgetsBinding.instance.addObserver(this);
      FirebaseAuth.instance.authStateChanges().listen(_accountChanged,onError:(_){});
      FirebaseMessaging.instance.onTokenRefresh.listen((token){
        if(_marketing){_token=token;_mark();_schedule(wake:true);}
      },onError:(_){});
      _accountChanged(FirebaseAuth.instance.currentUser);
    }catch(_){ /* optional service never interrupts the app */ }
  }
  void _accountChanged(User? user){
    if(_uid==user?.uid)return;
    _generation++;_timer?.cancel();_timer=null;_events.clear();_orders.clear();
    _uid=user?.uid;_analytics=false;_marketing=false;_revision=0;
    _inviteCode=null;_pendingCode=null;_token=null;_androidScope=null;_dirty=false;_failures=0;_lastOpen=null;
    if(ready){
      try{
        final state=jsonDecode(_prefs!.getString(_key)??'{}');
        if(state is Map){
          _analytics=state['analytics']==true;
          _marketing=_analytics&&state['marketing']==true;
          _revision=int.tryParse(state['revision'].toString())??0;
        }
      }catch(_){}
      if(_revision>0){_mark();_schedule();}
      if(_analytics&&!_staff){
        _open();unawaited(_refreshPush());unawaited(_readReferrer());unawaited(_recoverProofs());unawaited(_readAndroidScope());
      }
    }
    _changed();
  }

  Future<bool> setConsent({required bool analytics,required bool marketing}) async {
    if(!ready||_staff||_consentBusy)return false;
    _consentBusy=true;
    final generation=_generation;
    final key=_key;
    try{
      if(!analytics){
        _analytics=false;_marketing=false;_events.clear();_orders.clear();_pendingCode=null;_token=null;_inviteCode=null;
        _changed();
      }
      final rev=max(_revision+1,DateTime.now().millisecondsSinceEpoch);
      final promo=analytics&&marketing;
      if(!await _prefs!.setString(key,jsonEncode({'revision':rev,'analytics':analytics,'marketing':promo})))return false;
      if(generation!=_generation)return false;
      _analytics=analytics;_marketing=promo;_revision=rev;
      if(!promo)_token=null;
      if(analytics){_lastOpen=null;_open();unawaited(_refreshPush());unawaited(_readReferrer());unawaited(_recoverProofs());unawaited(_readAndroidScope());}
      _mark();_schedule(wake:true,immediate:true);_changed();
      return true;
    }catch(_){return false;}finally{_consentBusy=false;}
  }

  void _open(){
    if(!_analytics||_staff)return;
    final now=DateTime.now();
    if(_lastOpen!=null&&now.difference(_lastOpen!).inSeconds<15)return;
    _lastOpen=now;record('app_open');_schedule(wake:true);
  }
  @override void didChangeAppLifecycleState(AppLifecycleState state){
    if(state==AppLifecycleState.resumed){
      if(_analytics&&!_staff){_open();unawaited(_refreshPush());unawaited(_readReferrer());unawaited(_recoverProofs());}
      if(_revision>0){_mark();_schedule(wake:true);}
    }else if(state==AppLifecycleState.paused&&_analytics&&!_staff){
      record('app_background');_schedule(immediate:true);
    }
  }

  void record(String type,{int? areaId,int? restaurantId,int? productId,int? cartCount,int? messageId,String? sourceOrderId}){
    if(!enabled||!ready||!_analytics||_staff||!_types.contains(type))return;
    final area=areaId??_area;
    final e=<String,dynamic>{'event_id':_uuid.v4(),'type':type,'client_ms':DateTime.now().millisecondsSinceEpoch,
      if(area!=null&&area>0)'area_id':area,
      if(restaurantId!=null&&restaurantId>0)'restaurant_id':restaurantId,
      if(productId!=null&&productId>0)'product_id':productId,
      if(cartCount!=null)'cart_count':cartCount.clamp(0,9999),
      if(messageId!=null&&messageId>0)'message_id':messageId,
      if(sourceOrderId!=null)'source_order_id':sourceOrderId};
    if(_events.length>=120)_events.removeAt(0);
    _events.add(e);_mark();_schedule();
    if(type=='area_selected')unawaited(_readReferrer());
  }

  // Only the server may confirm ownership/delivery. The proof is already
  // generated by checkout and sent to Woo; it is not a new checkout request.
  void orderSubmitted(int id,String proof){
    if(id<=0||!_analytics||!ready||_staff)return;
    record('order_submitted_hint',sourceOrderId:id.toString());
    _orders[id.toString()]=proof;
    while(_orders.length>20){_orders.remove(_orders.keys.first);}
    _mark();_schedule();
  }
  Future<void> _recoverProofs() async{
    if(!ready||!_analytics||_staff)return;
    final gen=_generation;
    try{
      final rows=jsonDecode(_prefs!.getString('order_history')??'[]');
      if(rows is! List)return;
      final linked=(_prefs!.getStringList('beytei_growth_linked_$_uid')??[]).toSet();
      for(final row in rows.take(10)){
        if(gen!=_generation||!_analytics)return;
        if(row is! Map)continue;
        final id=row['id']?.toString()??'';
        if(!RegExp(r'^[1-9][0-9]{0,17}$').hasMatch(id)||linked.contains(id)||_orders.containsKey(id))continue;
        final key=await _secure.read(key:'beytei_customer_order_key_v42_'+id);
        if(key!=null&&key.length==36&&gen==_generation&&_analytics&&_orders.length<20)_orders[id]=key;
      }
      if(_orders.isNotEmpty){_mark();_schedule();}
    }catch(_){}
  }
  Future<void> _refreshPush() async{
    if(!_marketing||_fetchingPush||_staff)return;
    _fetchingPush=true;final gen=_generation;
    try{
      final settings=await FirebaseMessaging.instance.getNotificationSettings();
      final permitted=settings.authorizationStatus==AuthorizationStatus.authorized||settings.authorizationStatus==AuthorizationStatus.provisional;
      String? token;
      if(permitted)token=await FirebaseMessaging.instance.getToken().timeout(const Duration(seconds:5));
      if(gen==_generation&&_marketing&&_token!=token){_token=token;_mark();_schedule();}
    }catch(_){}finally{_fetchingPush=false;}
  }
  Future<void> _readAndroidScope() async {
    if(!Platform.isAndroid||!_analytics||_androidScope!=null||_staff)return;
    final gen=_generation;
    try{
      final raw=await _native.invokeMethod<String>('androidScopeId').timeout(const Duration(seconds:2));
      if(gen==_generation&&_analytics&&raw!=null&&RegExp(r'^[0-9a-fA-F]{8,32}
    if(!Platform.isAndroid||!ready||!_analytics||_readingReferrer||_staff)return;
    if(_prefs!.getBool('beytei_growth_referrer_done_$_uid')==true)return;
    _readingReferrer=true;final gen=_generation;
    try{
      final value=await _native.invokeMethod<String>('installReferrer').timeout(const Duration(seconds:8));
      if(gen!=_generation||!_analytics||value==null)return;
      final q=Uri.splitQueryString(value);
      final code=q['beytei_code'];
      if(code!=null&&RegExp(r'^[A-Za-z0-9_-]{3,64}$').hasMatch(code)){
        _pendingCode=code;_mark();_schedule();
      }else{
        await _prefs!.setBool('beytei_growth_referrer_done_$_uid',true);
      }
    }catch(_){}finally{_readingReferrer=false;}
  }

  void _schedule({bool wake=false,bool immediate=false}){
    if(!enabled||!ready||_revision==0||_staff)return;
    if(wake)_failures=0;
    if(_failures>=5||_busy)return;
    if(immediate){_timer?.cancel();_timer=null;}
    if(_timer!=null)return;
    final seconds=_failures==0?(immediate?0:4):min(120,4*(1<<_failures));
    _timer=Timer(Duration(seconds:seconds),(){_timer=null;unawaited(_flush());});
  }

  Future<Map<String,dynamic>?> _call(String path,{Map<String,dynamic>? body}) async{
    final user=FirebaseAuth.instance.currentUser;
    if(user==null||user.uid!=_uid)return null;
    final jwt=await user.getIdToken().timeout(const Duration(seconds:5));
    if(jwt==null||FirebaseAuth.instance.currentUser?.uid!=user.uid)return null;
    final headers={'Authorization':'Bearer $jwt','Accept':'application/json','Content-Type':'application/json'};
    final uri=Uri.parse('$_base/$path');
    final response=await (body==null?http.get(uri,headers:headers):http.post(uri,headers:headers,body:jsonEncode(body))).timeout(const Duration(seconds:7));
    if(response.statusCode<200||response.statusCode>=300)return null;
    final parsed=jsonDecode(response.body);
    return parsed is Map?Map<String,dynamic>.from(parsed):null;
  }
  Future<void> _flush() async{
    if(_busy||!ready||_revision==0||_staff||(!_dirty&&_events.isEmpty&&_orders.isEmpty&&_pendingCode==null))return;
    _busy=true;final generation=_generation;final version=_version;
    final batch=_events.take(20).toList(growable:false);
    try{
      final data=await _call('sync',body:{
        'install_id':_install,'platform':Platform.isAndroid?'android':'ios','revision':_revision,
        'analytics':_analytics,'marketing':_marketing,
        if(_analytics&&(_area??0)>0)'area_id':_area,
        if(_marketing&&_token!=null)'fcm_token':_token,
        if(_analytics&&_androidScope!=null)'android_scope_id':_androidScope,
        'events':_analytics?batch:[],
      });
      if(generation!=_generation)return;
      if(data==null||data['success']!=true){_failures++;return;}
      final ids=batch.map((e)=>e['event_id']).toSet();
      _events.removeWhere((e)=>ids.contains(e['event_id']));
      if(version==_version)_dirty=false;
      _inviteCode=data['invite_code']?.toString();_failures=0;_changed();
      if(_analytics&&_pendingCode!=null&&(_area??0)>0){
        final code=_pendingCode!;
        final result=await _call('claim',body:{'code':code});
        if(generation!=_generation||!_analytics)return;
        if(result?['success']==true){
          _pendingCode=null;
          await _prefs!.setBool('beytei_growth_referrer_done_$_uid',true);
        }else{_pendingCode=null;} // manual code entry is the fallback; do not loop
      }
      if(_analytics&&_orders.isNotEmpty){
        final entry=_orders.entries.first;
        final result=await _call('order',body:{'source_order_id':entry.key,'checkout_key':entry.value});
        if(generation!=_generation||!_analytics)return;
        if(result?['success']==true){
          _orders.remove(entry.key);
          final k='beytei_growth_linked_$_uid';
          final ids=(_prefs!.getStringList(k)??[]).where((v)=>v!=entry.key).toList()..insert(0,entry.key);
          await _prefs!.setStringList(k,ids.take(50).toList());
        }else{_failures++;}
      }
    }catch(_){if(generation==_generation)_failures++;}
    finally{
      _busy=false;
      if(_dirty||_events.isNotEmpty||_orders.isNotEmpty||(_pendingCode!=null&&(_area??0)>0))_schedule();
    }
  }
  Future<Map<String,dynamic>?> account()async{
    if(!ready||!_analytics||_staff)return null;
    try{return await _call('account');}catch(_){return null;}
  }
  Future<Map<String,dynamic>?> claim(String code)async{
    if(!ready||!_analytics||_staff||!RegExp(r'^[A-Za-z0-9_-]{3,64}$').hasMatch(code))return null;
    try{
      final result=await _call('claim',body:{'code':code});
      if(result?['success']==true)record('referral_open');
      return result;
    }catch(_){return null;}
  }
}
).hasMatch(raw)){
        _androidScope=raw.toLowerCase();_mark();_schedule();
      }
    }catch(_){}
  }
  Future<void> _readReferrer()async{
    if(!Platform.isAndroid||!ready||!_analytics||_readingReferrer||_staff)return;
    if(_prefs!.getBool('beytei_growth_referrer_done_$_uid')==true)return;
    _readingReferrer=true;final gen=_generation;
    try{
      final value=await _native.invokeMethod<String>('installReferrer').timeout(const Duration(seconds:8));
      if(gen!=_generation||!_analytics||value==null)return;
      final q=Uri.splitQueryString(value);
      final code=q['beytei_code'];
      if(code!=null&&RegExp(r'^[A-Za-z0-9_-]{3,64}$').hasMatch(code)){
        _pendingCode=code;_mark();_schedule();
      }else{
        await _prefs!.setBool('beytei_growth_referrer_done_$_uid',true);
      }
    }catch(_){}finally{_readingReferrer=false;}
  }

  void _schedule({bool wake=false,bool immediate=false}){
    if(!enabled||!ready||_revision==0||_staff)return;
    if(wake)_failures=0;
    if(_failures>=5||_busy)return;
    if(immediate){_timer?.cancel();_timer=null;}
    if(_timer!=null)return;
    final seconds=_failures==0?(immediate?0:4):min(120,4*(1<<_failures));
    _timer=Timer(Duration(seconds:seconds),(){_timer=null;unawaited(_flush());});
  }

  Future<Map<String,dynamic>?> _call(String path,{Map<String,dynamic>? body}) async{
    final user=FirebaseAuth.instance.currentUser;
    if(user==null||user.uid!=_uid)return null;
    final jwt=await user.getIdToken().timeout(const Duration(seconds:5));
    if(jwt==null||FirebaseAuth.instance.currentUser?.uid!=user.uid)return null;
    final headers={'Authorization':'Bearer $jwt','Accept':'application/json','Content-Type':'application/json'};
    final uri=Uri.parse('$_base/$path');
    final response=await (body==null?http.get(uri,headers:headers):http.post(uri,headers:headers,body:jsonEncode(body))).timeout(const Duration(seconds:7));
    if(response.statusCode<200||response.statusCode>=300)return null;
    final parsed=jsonDecode(response.body);
    return parsed is Map?Map<String,dynamic>.from(parsed):null;
  }
  Future<void> _flush() async{
    if(_busy||!ready||_revision==0||_staff||(!_dirty&&_events.isEmpty&&_orders.isEmpty&&_pendingCode==null))return;
    _busy=true;final generation=_generation;final version=_version;
    final batch=_events.take(20).toList(growable:false);
    try{
      final data=await _call('sync',body:{
        'install_id':_install,'platform':Platform.isAndroid?'android':'ios','revision':_revision,
        'analytics':_analytics,'marketing':_marketing,
        if(_analytics&&(_area??0)>0)'area_id':_area,
        if(_marketing&&_token!=null)'fcm_token':_token,
        'events':_analytics?batch:[],
      });
      if(generation!=_generation)return;
      if(data==null||data['success']!=true){_failures++;return;}
      final ids=batch.map((e)=>e['event_id']).toSet();
      _events.removeWhere((e)=>ids.contains(e['event_id']));
      if(version==_version)_dirty=false;
      _inviteCode=data['invite_code']?.toString();_failures=0;_changed();
      if(_analytics&&_pendingCode!=null&&(_area??0)>0){
        final code=_pendingCode!;
        final result=await _call('claim',body:{'code':code});
        if(generation!=_generation||!_analytics)return;
        if(result?['success']==true){
          _pendingCode=null;
          await _prefs!.setBool('beytei_growth_referrer_done_$_uid',true);
        }else{_pendingCode=null;} // manual code entry is the fallback; do not loop
      }
      if(_analytics&&_orders.isNotEmpty){
        final entry=_orders.entries.first;
        final result=await _call('order',body:{'source_order_id':entry.key,'checkout_key':entry.value});
        if(generation!=_generation||!_analytics)return;
        if(result?['success']==true){
          _orders.remove(entry.key);
          final k='beytei_growth_linked_$_uid';
          final ids=(_prefs!.getStringList(k)??[]).where((v)=>v!=entry.key).toList()..insert(0,entry.key);
          await _prefs!.setStringList(k,ids.take(50).toList());
        }else{_failures++;}
      }
    }catch(_){if(generation==_generation)_failures++;}
    finally{
      _busy=false;
      if(_dirty||_events.isNotEmpty||_orders.isNotEmpty||(_pendingCode!=null&&(_area??0)>0))_schedule();
    }
  }
  Future<Map<String,dynamic>?> account()async{
    if(!ready||!_analytics||_staff)return null;
    try{return await _call('account');}catch(_){return null;}
  }
  Future<Map<String,dynamic>?> claim(String code)async{
    if(!ready||!_analytics||_staff||!RegExp(r'^[A-Za-z0-9_-]{3,64}$').hasMatch(code))return null;
    try{
      final result=await _call('claim',body:{'code':code});
      if(result?['success']==true)record('referral_open');
      return result;
    }catch(_){return null;}
  }
}
