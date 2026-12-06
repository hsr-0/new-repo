import 'dart:async';
import 'dart:convert';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

typedef Json = Map<String, dynamic>;
Json asJson(dynamic x) => Map<String, dynamic>.from(x as Map);
List<Json> rows(dynamic x) => (x as List? ?? []).map(asJson).toList();
int integer(dynamic x) => int.tryParse('$x') ?? 0;
String text(dynamic x) => x?.toString() ?? '';
String money(dynamic x) => '${integer(x).toString().replaceAllMapped(RegExp(r"\B(?=(\d{3})+(?!\d))"), (_) => ",")} د.ع';
class CosmeticError implements Exception {
  final String code, message; final int status;
  CosmeticError(this.code,this.message,this.status);
  @override String toString()=>message;
}
class CosmeticApi {
  static final guest=CosmeticApi._(false), manager=CosmeticApi._(true);
  static const storage=FlutterSecureStorage();
  static const base='https://cosmetic.beytei.com/wp-json/beytei-cosmetic/v1';
  final bool isManager; String? _token; Future<void>? _initializing;
  final http.Client _client=http.Client();
  bool _legacyBearer=false, _queryRoute=false;
  CosmeticApi._(this.isManager);
  String get key=>isManager?'bc1_manager_token':'bc1_guest_token';
  Future<void> ensure() async {
    if(_token!=null)return;
    final old=_initializing;if(old!=null)return old;
    final f=_load();_initializing=f;try{await f;}finally{_initializing=null;}
  }
  Future<void> _load() async {
    final saved=await storage.read(key:key);
    if(saved!=null){if(!RegExp(r'^[a-f0-9]{64}
    if(isManager)throw CosmeticError('unauthorized','سجّل دخول المدير',401);
    final r=await request('/guest',method:'POST',public:true,body:{});
    final token=text(r['token']);if(token.length!=64)throw CosmeticError('session_failed','تعذر إنشاء الجلسة',503);
    await storage.write(key:key,value:token);_token=token;
  }
  Future<bool> restoreManager() async {try{await ensure();final r=await post('/session',{});return r['role']=='manager';}catch(_){return false;}}
  Future<void> login(String user,String password) async {
    final r=await request('/manager/login',method:'POST',public:true,body:{'username':user,'password':password});
    final token=text(r['token']);if(token.length!=64)throw CosmeticError('login_failed','تعذر تسجيل الدخول',401);await storage.write(key:key,value:token);_token=token;
  }
  Future<void> logout() async {await post('/logout',{});await storage.delete(key:key);_token=null;}
  Future<Json> get(String path,{bool public=false,Map<String,String>? query})=>request(path,public:public,query:query);
  Future<Json> post(String path,Json body)=>request(path,method:'POST',body:body);
  /// Never send a credential in the URL or follow a redirect with it.
  Future<Json> _send(String path,String method,{required bool public,Json? body,Map<String,String>? query,required bool bearer,required bool queryRoute})async{
    final uri=queryRoute
      ? Uri.https('cosmetic.beytei.com','/',{'rest_route':'/beytei-cosmetic/v1'+path,...?query})
      : Uri.parse(base+path).replace(queryParameters:query);
    final req=http.Request(method,uri)..followRedirects=false;
    req.headers.addAll({'Accept':'application/json','Content-Type':'application/json; charset=utf-8','Cache-Control':'no-cache',
      if(!public&&bearer)'Authorization':'Bearer '+(_token??''),
      if(!public&&!bearer)'X-Beytei-Cosmetic-Session':_token??''});
    if(method!='GET')req.body=jsonEncode(body??{});
    final res=await (()async{final stream=await _client.send(req);return http.Response.fromStream(stream);})().timeout(const Duration(seconds:18));
    dynamic decoded;
    try{decoded=jsonDecode(utf8.decode(res.bodyBytes));}catch(_){
      throw CosmeticError(res.statusCode==404?'route_html':'network','الخدمة غير متاحة مؤقتاً، حاول مرة أخرى.',res.statusCode);
    }
    if(res.statusCode<200||res.statusCode>=300){
      final code=decoded is Map?text(decoded['code']):'';
      final msg=decoded is Map?text(decoded['message']):'';
      final safeCode=RegExp(r'^[a-zA-Z0-9_-]{1,64}$').hasMatch(code)?code:'unknown';
      debugPrint('[CosmeticAPI] '+method+' '+path+' HTTP '+res.statusCode.toString()+' code='+safeCode);
      final message=code=='rest_no_route'?'خدمة الكوزمتك غير متاحة حالياً. حاول لاحقاً.':
        RegExp(r'[\u0600-\u06FF]').hasMatch(msg)&&msg.length<240?msg:'تعذر إكمال العملية، حاول مرة أخرى.';
      throw CosmeticError(code,message,res.statusCode);
    }
    if(decoded is! Map)throw CosmeticError('response_invalid','تعذر تحميل البيانات. حاول مرة أخرى.',res.statusCode);
    return asJson(decoded);
  }
  Future<Json> _transport(String path,String method,{required bool public,Json? body,Map<String,String>? query})async{
    try{
      return await _send(path,method,public:public,body:body,query:query,bearer:_legacyBearer,queryRoute:_queryRoute);
    }on CosmeticError catch(e){
      // Only a confirmed REST route miss (never an ambiguous HTML error).
      if(!_queryRoute&&e.status==404&&e.code=='rest_no_route'){
        final result=await _send(path,method,public:public,body:body,query:query,bearer:_legacyBearer,queryRoute:true);
        _queryRoute=true;return result;
      }
      rethrow;
    }
  }
  Future<Json> request(String path,{String method='GET',bool public=false,Json? body,Map<String,String>? query})async{
    try{
      if(!public)await ensure();
      try{return await _transport(path,method,public:public,body:body,query:query);}
      on CosmeticError catch(e){
        // Explicit pre-handler rejection only; never repeat a timed-out mutation.
        if(!public&&!_legacyBearer&&e.status==401&&['unauthorized','session_header_missing'].contains(e.code)){
          final result=await _send(path,method,public:false,body:body,query:query,bearer:true,queryRoute:_queryRoute);
          _legacyBearer=true;return result;
        }
        rethrow;
      }
    }on CosmeticError{rethrow;}
    catch(e){
      debugPrint('[CosmeticAPI] '+method+' '+path+' '+e.runtimeType.toString());
      throw CosmeticError('network','تعذر الاتصال حالياً، حاول مرة أخرى.',0);
    }
  }
  Future<Json> sync({bool? marketing,int? cartCount,bool ask=false,String? event})async{
    // Permission must not be blocked by a guest API error.
    String? token;bool permitted=false;
    try{
      final f=FirebaseMessaging.instance;
      final p=ask?await f.requestPermission(alert:true,badge:true,sound:true):await f.getNotificationSettings();
      permitted=p.authorizationStatus==AuthorizationStatus.authorized||p.authorizationStatus==AuthorizationStatus.provisional;
      if(permitted){
        if(!kIsWeb&&defaultTargetPlatform==TargetPlatform.iOS&&await f.getAPNSToken()==null){
          token=null;
        }else{
          token=await f.getToken().timeout(const Duration(seconds:8));
        }
      }else{token='';}
    }catch(e){debugPrint('[CosmeticFCM] '+e.runtimeType.toString());}
    final result=await post('/session',{if(token!=null)'fcm_token':token,if(marketing!=null)'marketing':marketing,if(cartCount!=null)'cart_count':cartCount,if(event!=null)'event':event});
    return {...result,'notification_permitted':permitted,'token_registered':token!=null&&token.isNotEmpty};
  }
  Future<Json> event(String name)=>post('/session',{'event':name});
  Future<Json> registerToken(String token)=>post('/session',{'fcm_token':token});
}
class CosmeticCart extends ChangeNotifier {
  static final instance=CosmeticCart._(); CosmeticCart._();
  final Map<int,Json> items={}; Json? pending; bool loaded=false; String note='';
  Future<void>? _loading, _staging; Future<void> _writes=Future.value(),_syncWrites=Future.value();
  int get count=>items.values.fold(0,(n,x)=>n+integer(x['qty']));
  int get subtotal=>items.values.fold(0,(n,x)=>n+integer(x['qty'])*integer(x['price']));
  List<Json> get payload=>items.values.map((x)=>{'id':integer(x['id']),'qty':integer(x['qty'])}).toList();
  Future<void> load()async{if(loaded)return;if(_loading!=null)return _loading!;_loading=_load();try{await _loading;}finally{_loading=null;}}
  Future<void> _load()async{final p=await SharedPreferences.getInstance();try{for(final x in rows(jsonDecode(p.getString('bc1_cart')??'[]'))){items[integer(x['id'])]=x;}}catch(_){}note=p.getString('bc1_note')??'';final raw=await CosmeticApi.storage.read(key:'bc1_pending');if(raw!=null)pending=asJson(jsonDecode(raw));loaded=true;notifyListeners();}
  void change(Json item,int delta){if(pending!=null||!loaded)return;final id=integer(item['id']);final n=integer(items[id]?['qty'])+delta;if(n<=0){items.remove(id);}else{if(n>50||(!items.containsKey(id)&&items.length>=40))return;items[id]={...item,'qty':n};} _persist();notifyListeners();}
  void setNote(String value){note=value;_writes=_writes.catchError((_){ }).then((_)async{final p=await SharedPreferences.getInstance();await p.setString('bc1_note',value);});}
  void remove(Json item){if(pending!=null||!loaded)return;items.remove(integer(item['id']));_persist();notifyListeners();}
  void _persist(){final encoded=jsonEncode(items.values.toList()),n=count;_writes=_writes.catchError((_){ }).then((_)async{final p=await SharedPreferences.getInstance();await p.setString('bc1_cart',encoded);});_syncWrites=_syncWrites.catchError((_){ }).then((_)async{await CosmeticApi.guest.post('/session',{'cart_count':n});}).catchError((_){ });}
  Future<void> stage(Json body)async{if(pending!=null)return;final prior=_staging;if(prior!=null){await prior;return;}final f=_stage(body);_staging=f;try{await f;}finally{_staging=null;}}
  Future<void> _stage(Json body)async{if(pending!=null)return;final p={...body,'request_id':const Uuid().v4()};await CosmeticApi.storage.write(key:'bc1_pending',value:jsonEncode(p));pending=p;notifyListeners();}
  Future<void> clearPending()async{await CosmeticApi.storage.delete(key:'bc1_pending');pending=null;notifyListeners();}
  Future<void> complete()async{items.clear();await _writes.catchError((_){ });final p=await SharedPreferences.getInstance();await p.setString('bc1_cart','[]');note='';await p.remove('bc1_note');await clearPending();_syncWrites=_syncWrites.catchError((_){ }).then((_)async{await CosmeticApi.guest.post('/session',{'cart_count':0});}).catchError((_){ });notifyListeners();}
}
).hasMatch(saved))throw CosmeticError('session_invalid','تعذر استعادة الجلسة المحفوظة.',401);_token=saved;return;}
    if(isManager)throw CosmeticError('unauthorized','سجّل دخول المدير',401);
    final r=await request('/guest',method:'POST',public:true,body:{});
    final token=text(r['token']);if(token.length!=64)throw CosmeticError('session_failed','تعذر إنشاء الجلسة',503);
    await storage.write(key:key,value:token);_token=token;
  }
  Future<bool> restoreManager() async {try{await ensure();final r=await post('/session',{});return r['role']=='manager';}catch(_){return false;}}
  Future<void> login(String user,String password) async {
    final r=await request('/manager/login',method:'POST',public:true,body:{'username':user,'password':password});
    final token=text(r['token']);if(token.length!=64)throw CosmeticError('login_failed','تعذر تسجيل الدخول',401);await storage.write(key:key,value:token);_token=token;
  }
  Future<void> logout() async {await post('/logout',{});await storage.delete(key:key);_token=null;}
  Future<Json> get(String path,{bool public=false,Map<String,String>? query})=>request(path,public:public,query:query);
  Future<Json> post(String path,Json body)=>request(path,method:'POST',body:body);
  Future<Json> request(String path,{String method='GET',bool public=false,Json? body,Map<String,String>? query}) async {
    if(!public)await ensure();
    final uri=Uri.parse('$base$path').replace(queryParameters:query);
    final headers={'Content-Type':'application/json','Accept':'application/json',if(!public)'Authorization':'Bearer $_token'};
    try {
      final res=await (method=='GET'?http.get(uri,headers:headers):http.post(uri,headers:headers,body:jsonEncode(body??{}))).timeout(const Duration(seconds:22));
      dynamic decoded;try{decoded=jsonDecode(res.body);}catch(_){throw CosmeticError('network','تعذر الاتصال، حاول مرة أخرى.',res.statusCode);}
      if(res.statusCode<200||res.statusCode>=300){final code=decoded is Map?text(decoded['code']):'';final msg=decoded is Map?text(decoded['message']):'';throw CosmeticError(code,RegExp(r'[\u0600-\u06FF]').hasMatch(msg)&&msg.length<240?msg:'تعذر إكمال العملية، حاول مرة أخرى.',res.statusCode);}
      return asJson(decoded);
    }on CosmeticError{rethrow;}catch(_){throw CosmeticError('network','الاتصال غير مستقر. حاول مرة أخرى.',0);}
  }
  Future<Json> sync({bool? marketing,int? cartCount,bool ask=false,String? event}) async {
    await ensure();String? token;
    try{final f=FirebaseMessaging.instance;final p=ask?await f.requestPermission(alert:true,badge:true,sound:true):await f.getNotificationSettings();
      if(p.authorizationStatus==AuthorizationStatus.authorized||p.authorizationStatus==AuthorizationStatus.provisional){token=await f.getToken().timeout(const Duration(seconds:8));}else{token='';}
    }catch(_){}
    final result=await post('/session',{if(token!=null)'fcm_token':token,if(marketing!=null)'marketing':marketing,if(cartCount!=null)'cart_count':cartCount,if(event!=null)'event':event});return {...result,'token_registered':token!=null&&token.isNotEmpty};
  }
  Future<Json> event(String name)=>post('/session',{'event':name});
  Future<Json> registerToken(String token)=>post('/session',{'fcm_token':token});
}
class CosmeticCart extends ChangeNotifier {
  static final instance=CosmeticCart._(); CosmeticCart._();
  final Map<int,Json> items={}; Json? pending; bool loaded=false; String note='';
  Future<void>? _loading, _staging; Future<void> _writes=Future.value(),_syncWrites=Future.value();
  int get count=>items.values.fold(0,(n,x)=>n+integer(x['qty']));
  int get subtotal=>items.values.fold(0,(n,x)=>n+integer(x['qty'])*integer(x['price']));
  List<Json> get payload=>items.values.map((x)=>{'id':integer(x['id']),'qty':integer(x['qty'])}).toList();
  Future<void> load()async{if(loaded)return;if(_loading!=null)return _loading!;_loading=_load();try{await _loading;}finally{_loading=null;}}
  Future<void> _load()async{final p=await SharedPreferences.getInstance();try{for(final x in rows(jsonDecode(p.getString('bc1_cart')??'[]'))){items[integer(x['id'])]=x;}}catch(_){}note=p.getString('bc1_note')??'';final raw=await CosmeticApi.storage.read(key:'bc1_pending');if(raw!=null)pending=asJson(jsonDecode(raw));loaded=true;notifyListeners();}
  void change(Json item,int delta){if(pending!=null||!loaded)return;final id=integer(item['id']);final n=integer(items[id]?['qty'])+delta;if(n<=0){items.remove(id);}else{if(n>50||(!items.containsKey(id)&&items.length>=40))return;items[id]={...item,'qty':n};} _persist();notifyListeners();}
  void setNote(String value){note=value;_writes=_writes.catchError((_){ }).then((_)async{final p=await SharedPreferences.getInstance();await p.setString('bc1_note',value);});}
  void remove(Json item){if(pending!=null||!loaded)return;items.remove(integer(item['id']));_persist();notifyListeners();}
  void _persist(){final encoded=jsonEncode(items.values.toList()),n=count;_writes=_writes.catchError((_){ }).then((_)async{final p=await SharedPreferences.getInstance();await p.setString('bc1_cart',encoded);});_syncWrites=_syncWrites.catchError((_){ }).then((_)async{await CosmeticApi.guest.post('/session',{'cart_count':n});}).catchError((_){ });}
  Future<void> stage(Json body)async{if(pending!=null)return;final prior=_staging;if(prior!=null){await prior;return;}final f=_stage(body);_staging=f;try{await f;}finally{_staging=null;}}
  Future<void> _stage(Json body)async{if(pending!=null)return;final p={...body,'request_id':const Uuid().v4()};await CosmeticApi.storage.write(key:'bc1_pending',value:jsonEncode(p));pending=p;notifyListeners();}
  Future<void> clearPending()async{await CosmeticApi.storage.delete(key:'bc1_pending');pending=null;notifyListeners();}
  Future<void> complete()async{items.clear();await _writes.catchError((_){ });final p=await SharedPreferences.getInstance();await p.setString('bc1_cart','[]');note='';await p.remove('bc1_note');await clearPending();_syncWrites=_syncWrites.catchError((_){ }).then((_)async{await CosmeticApi.guest.post('/session',{'cart_count':0});}).catchError((_){ });notifyListeners();}
}
