import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_callkit_incoming/entities/call_event.dart';
import 'package:flutter_callkit_incoming/flutter_callkit_incoming.dart';
import 'package:flutter_callkit_incoming/entities/call_kit_params.dart';
import 'package:flutter_callkit_incoming/entities/android_params.dart';
import 'package:flutter_callkit_incoming/entities/ios_params.dart';
import 'package:flutter_callkit_incoming/entities/notification_params.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'api.dart';

// Scope is deliberately distinct from restaurant/driver calls. An APNs or
// FCM payload carries a short-lived capability for this incoming call only.
final cosmeticNativeActive=ValueNotifier<Json?>(null);
final cosmeticNativeEnded=ValueNotifier<String?>(null);
final Set<String> _accepting={};
final Set<String> _finished={};
final Set<String> _shown={};
final Map<String,Json> _known={};
final cosmeticNativeMuted=ValueNotifier<bool>(false);
String? _nativeMuteId;
bool get cosmeticNativeBusy=>cosmeticNativeActive.value!=null||_accepting.isNotEmpty;
const _channel=MethodChannel('beytei_native_call');
final _uuidPattern=RegExp(r'^[a-fA-F0-9]{8}-[a-fA-F0-9]{4}-[a-fA-F0-9]{4}-[a-fA-F0-9]{4}-[a-fA-F0-9]{12}$');
String cosmeticUuid(dynamic v)=>text(v).toLowerCase();

Json? cosmeticPayload(dynamic raw){
  try{
    if(raw is! Map){
      raw=(raw as dynamic).toJson();
    }
    if(raw is! Map)return null;
    final top=asJson(raw);
    dynamic extra=top['extra'];
    if(extra is String)extra=jsonDecode(extra);
    final p=<String,dynamic>{...top,if(extra is Map)...asJson(extra)};
    if(p['call_scope']!='cosmetic')return null;
    final id=cosmeticUuid(p['uuid']??p['id']);
    if(!_uuidPattern.hasMatch(id))return null;
    return {...p,'id':id,'uuid':id};
  }catch(_){return null;}
}
bool cosmeticCallSignal(dynamic raw)=>cosmeticPayload(raw)!=null;
Json? cosmeticEventPayload(dynamic event){
  try{
    final p=cosmeticPayload((event as dynamic).callKitParams);
    if(p!=null)return p;
  }catch(_){}
  try{return cosmeticPayload((event as dynamic).body);}catch(_){}
  return cosmeticPayload(event);
}
String cosmeticEventId(dynamic event){try{return cosmeticUuid((event as dynamic).id);}catch(_){}try{return cosmeticUuid((event as dynamic).callKitParams.id);}catch(_){}return '';}
String cosmeticEventName(dynamic event){
  final s=event.runtimeType.toString()+' '+event.toString();
  if(s.contains('CallEventActionCallAccept')||s.contains('actionCallAccept'))return 'accept';
  if(s.contains('CallEventActionCallDecline')||s.contains('actionCallDecline'))return 'decline';
  if(s.contains('CallEventActionCallEnded')||s.contains('actionCallEnded'))return 'end';
  if(s.contains('CallEventActionCallTimeout')||s.contains('actionCallTimeout'))return 'timeout';
  if(s.contains('CallEventActionCallIncoming')||s.contains('actionCallIncoming'))return 'incoming';
  if(s.contains('CallEventActionCallToggleMute'))return 'mute';
  return '';
}
bool _keyValid(Json p)=>RegExp(r'^[a-f0-9]{64}$').hasMatch(text(p['call_key']))&&_uuidPattern.hasMatch(text(p['uuid']))&&['guest','manager'].contains(p['target_role']);
Future<Json> cosmeticNativeRequest(Json p,{String? action})async{
  if(!_keyValid(p))throw CosmeticError('not_found','المكالمة غير متاحة.',404);
  final uri=Uri.parse(CosmeticApi.base+'/native-calls/'+text(p['uuid']));
  final client=http.Client();
  try{
    final req=http.Request(action==null?'GET':'POST',uri)..followRedirects=false;
    req.headers.addAll({'Accept':'application/json','Content-Type':'application/json','Cache-Control':'no-cache','X-Beytei-Call-Key':text(p['call_key'])});
    if(action!=null)req.body=jsonEncode({'action':action});
    final res=await (()async=>http.Response.fromStream(await client.send(req)))().timeout(const Duration(seconds:8));
    if(res.statusCode!=200)throw CosmeticError('call_unavailable','المكالمة غير متاحة.',res.statusCode);
    return asJson(jsonDecode(utf8.decode(res.bodyBytes)));
  }finally{client.close();}
}
Future<void> rememberCosmeticPayload(Json p)async{
  if(!_keyValid(p))return;
  final id=text(p['uuid']);_known[id]=p;
  if(_known.length>30)_known.remove(_known.keys.first);
  if(Platform.isAndroid){
    try{
      final prefs=await SharedPreferences.getInstance();
      await prefs.setInt('bc108_owned_'+id,DateTime.now().millisecondsSinceEpoch);
      await CosmeticApi.storage.write(key:'bc108_call_'+id,value:jsonEncode(p));
      // Prune expired call capabilities; they are not account credentials.
      final now=DateTime.now().millisecondsSinceEpoch;
      for(final k in prefs.getKeys().where((k)=>k.startsWith('bc108_owned_')).toList()){
        if(now-(prefs.getInt(k)??0)>7500000){
          await CosmeticApi.storage.delete(key:'bc108_call_'+k.substring('bc108_owned_'.length));
          await prefs.remove(k);
        }
      }
    }catch(_){}
  }
}
Future<Json?> knownCosmeticPayload(String id)async{
  if(!_uuidPattern.hasMatch(id))return null;
  if(_known.containsKey(id))return _known[id];
  final active=cosmeticNativeActive.value;
  if(active!=null&&cosmeticUuid(active['uuid'])==id)return active;
  if(Platform.isAndroid){
    try{final raw=await CosmeticApi.storage.read(key:'bc108_call_'+id);if(raw!=null)return cosmeticPayload(jsonDecode(raw));}catch(_){}
  }
  return null;
}
Future<bool> isKnownCosmeticId(String id)async{
  if(!_uuidPattern.hasMatch(id))return false;
  if(_known.containsKey(id)||_finished.contains(id)||_accepting.contains(id))return true;
  try{final prefs=await SharedPreferences.getInstance();await prefs.reload();return prefs.containsKey('bc108_owned_'+id)||prefs.containsKey('bc108_cancel_'+id);}catch(_){return false;}
}
Future<Json?> resolveCosmeticEvent(dynamic e)async{
  final payload=cosmeticEventPayload(e);
  if(payload!=null)return payload;
  return knownCosmeticPayload(cosmeticEventId(e));
}
@pragma('vm:entry-point')
Future<void> cosmeticCallBackgroundEvent(CallEvent event)async{
  if(!Platform.isAndroid)return;
  final p=await resolveCosmeticEvent(event);if(p==null||!_keyValid(p))return;
  final action=cosmeticEventName(event),id=text(p['uuid']);
  if(!['accept','decline','end','timeout'].contains(action))return;
  try{
    if(await _cancelled(id))return;
    if(action=='accept'){
      await rememberCosmeticPayload(p);
      final prefs=await SharedPreferences.getInstance();
      await prefs.setString('bc108_pending_answer',id);
      // Only an actual system answer sets this marker. Main engine performs
      // the same idempotent action and starts the audio session.
      await cosmeticNativeRequest(p,action:'accept');
    }else{
      await _markFinished(id);
      await cosmeticNativeRequest(p,action:action);
    }
  }catch(_){}
}
Future<void> restoreCosmeticAccepted({bool otherCall=false})async{
  try{
    final prefs=await SharedPreferences.getInstance();await prefs.reload();
    final pending=prefs.getString('bc108_pending_answer');
    if(pending!=null){
      final p=await knownCosmeticPayload(pending);
      await prefs.remove('bc108_pending_answer');
      if(p!=null&&!await _cancelled(pending)){
        await handleCosmeticNativeEvent('accept',p,otherCall:otherCall);
      }
    }
    // Use the raw map, not the plugin's typed activeCalls conversion: it
    // omits isAccepted in some releases. Never answer a still-ringing call.
    final raw=await const MethodChannel('flutter_callkit_incoming').invokeMethod<dynamic>('activeCalls');
    if(raw is List)for(final item in raw){
      if(item is! Map||(item['isAccepted']!=true&&item['accepted']!=true))continue;
      final p=cosmeticPayload(item);if(p!=null)await handleCosmeticNativeEvent('accept',p,otherCall:otherCall);
    }
  }catch(_){}
}
Future<bool> _cancelled(String id)async{
  if(_finished.contains(id))return true;
  try{
    final prefs=await SharedPreferences.getInstance();await prefs.reload();
    final at=prefs.getInt('bc108_cancel_'+id)??0,age=DateTime.now().millisecondsSinceEpoch-at;
    return at>0&&age>=0&&age<180000;
  }catch(_){return false;}
}
Future<void> _markFinished(String id)async{
  _finished.add(id);if(_finished.length>100)_finished.remove(_finished.first);
  try{
    final prefs=await SharedPreferences.getInstance();
    await prefs.setInt('bc108_cancel_'+id,DateTime.now().millisecondsSinceEpoch);
    // Keep only recent markers, never store the capability in preferences.
    final now=DateTime.now().millisecondsSinceEpoch;
    for(final k in prefs.getKeys().where((k)=>k.startsWith('bc108_cancel_')).toList()){
      if(now-(prefs.getInt(k)??0)>180000)await prefs.remove(k);
    }
  }catch(_){}
}
Future<void> closeCosmeticSystemCall(String id)async{
  if(!_uuidPattern.hasMatch(id))return;
  try{
    if(Platform.isIOS){
      final ok=await _channel.invokeMethod<bool>('endNativeCall',{'callId':id});
      if(ok==true)return;
    }
    await FlutterCallkitIncoming.endCall(id);
  }catch(_){}
}
Future<void> cancelCosmeticNative(Json raw)async{
  final p=cosmeticPayload(raw);if(p==null)return;final id=text(p['uuid']);
  await _markFinished(id);
  if(cosmeticUuid(cosmeticNativeActive.value?['uuid'])==id)cosmeticNativeEnded.value=id;
  await closeCosmeticSystemCall(id);
}
Future<void> showCosmeticNativeIncoming(Json raw)async{
  // iOS incoming call display is solely owned by PushKit + the shared
  // native CallKit provider. Never display a second call from FCM.
  if(!Platform.isAndroid)return;
  final p=cosmeticPayload(raw);if(p==null||!_keyValid(p))return;
  final id=text(p['uuid']),remaining=integer(p['expires_at'])-DateTime.now().millisecondsSinceEpoch~/1000;
  if(remaining<=0||remaining>90||await _cancelled(id)||!_shown.add(id))return;
  if(_shown.length>100)_shown.remove(_shown.first);
  try{
    // Check the actual call before ringing; on a short network timeout still
    // allow the OS call UI, bounded by the server-issued expiry.
    try{final r=await cosmeticNativeRequest(p).timeout(const Duration(seconds:3));if(r['state']!='ringing')return;}
    on CosmeticError catch(e){if(e.status==404||e.status==403)return;}
    catch(_){}
    final left=integer(p['expires_at'])-DateTime.now().millisecondsSinceEpoch~/1000;
    if(left<=0||await _cancelled(id))return;
    await rememberCosmeticPayload(p);
    await FlutterCallkitIncoming.showCallkitIncoming(CallKitParams(
      id:id,nameCaller:text(p['nameCaller']),appName:'منصة بيتي',handle:'اتصال مجاني',type:0,
      duration:(left.clamp(1,60).toInt())*1000,textAccept:'رد',textDecline:'رفض',extra:p,
      android:const AndroidParams(isCustomNotification:true,isShowLogo:true,ringtonePath:'system_ringtone_default',
        backgroundColor:'#0955fa',actionColor:'#4CAF50',incomingCallNotificationChannelName:'Incoming Call',
        isShowCallID:false,isShowFullLockedScreen:true,isImportant:true),
      ios:const IOSParams(iconName:'CallKitLogo',handleType:'generic',supportsVideo:false,maximumCallGroups:2,maximumCallsPerCallGroup:1,
        audioSessionMode:'voiceChat',audioSessionActive:true,audioSessionPreferredSampleRate:44100.0,
        audioSessionPreferredIOBufferDuration:0.005,supportsDTMF:false,supportsHolding:false,supportsGrouping:false,supportsUngrouping:false),
      missedCallNotification:const NotificationParams(showNotification:true,isShowCallback:false,subtitle:'مكالمة فائتة من الكوزمتك'),
    ));
    if(await _cancelled(id))await closeCosmeticSystemCall(id);
  }catch(_){_shown.remove(id);}
}
Future<void> handleCosmeticNativeEvent(String event,Json raw,{bool otherCall=false})async{
  final p=cosmeticPayload(raw);if(p==null||!_keyValid(p))return;
  final id=text(p['uuid']);
  if(event=='incoming'){await rememberCosmeticPayload(p);return;}
  if(event=='accept'||event=='resume'){
    if(await _cancelled(id)){await closeCosmeticSystemCall(id);return;}
    if(cosmeticUuid(cosmeticNativeActive.value?['uuid'])==id||!_accepting.add(id))return;
    try{
      if(otherCall||cosmeticNativeActive.value!=null){await cosmeticNativeRequest(p,action:'decline');await _markFinished(id);await closeCosmeticSystemCall(id);return;}
      final result=await cosmeticNativeRequest(p,action:event=='resume'?'resume':'accept');
      if(await _cancelled(id)||result['state']!='accepted'||text(result['token']).isEmpty){
        await _markFinished(id);await closeCosmeticSystemCall(id);return;
      }
      await rememberCosmeticPayload(p);
      cosmeticNativeEnded.value=null;cosmeticNativeMuted.value=false;_nativeMuteId=id;
      cosmeticNativeActive.value={...p,'initial':result};
    }catch(_){try{await cosmeticNativeRequest(p,action:'end');}catch(_){}await _markFinished(id);await closeCosmeticSystemCall(id);}
    finally{_accepting.remove(id);}
    return;
  }
  if(!['decline','end','timeout'].contains(event))return;
  if(_finished.contains(id))return;
  await _markFinished(id);
  if(cosmeticUuid(cosmeticNativeActive.value?['uuid'])==id)cosmeticNativeEnded.value=id;
  try{await cosmeticNativeRequest(p,action:event);}catch(_){}
}
Future<void> finishCosmeticNative(Json p)async{
  final id=text(p['uuid']);
  await _markFinished(id);
  if(cosmeticUuid(cosmeticNativeActive.value?['uuid'])==id){cosmeticNativeActive.value=null;cosmeticNativeMuted.value=false;_nativeMuteId=null;}
  await closeCosmeticSystemCall(id);
}
Future<void> syncExistingCosmeticDevices()async{
  for(final api in [CosmeticApi.guest,CosmeticApi.manager]){
    try{
      if(await CosmeticApi.storage.read(key:api.key)!=null)await api.sync();
    }catch(_){}
  }
}

void applyCosmeticSystemMute(String id,bool muted){if(_nativeMuteId==id)cosmeticNativeMuted.value=muted;}
