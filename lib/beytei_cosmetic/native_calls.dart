import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:audio_session/audio_session.dart';
import 'package:livekit_client/livekit_client.dart' as lk;
import 'package:permission_handler/permission_handler.dart';
import 'package:flutter/services.dart';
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
final cosmeticNativeAudioState=ValueNotifier<String>('connecting');
final cosmeticNativeSpeaker=ValueNotifier<bool>(true);
DateTime? cosmeticNativeConnectedAt;
lk.Room? _nativeRoom;
lk.EventsListener<lk.RoomEvent>? _nativeListener;
Timer? _nativePoll;
bool _nativeStopping=false,_nativePolling=false;
int _nativeGeneration=0,_nativeFailures=0;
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
Future<void> cosmeticCallBackgroundEvent(dynamic event)async{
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
  if(cosmeticUuid(cosmeticNativeActive.value?['uuid'])==id){cosmeticNativeEnded.value=id;await finishCosmeticNative(p);}
  else await closeCosmeticSystemCall(id);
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
      unawaited(startCosmeticNativeAudio(p,result));
    }catch(_){try{await cosmeticNativeRequest(p,action:'end');}catch(_){}await _markFinished(id);await closeCosmeticSystemCall(id);}
    finally{_accepting.remove(id);}
    return;
  }
  if(!['decline','end','timeout'].contains(event))return;
  if(_finished.contains(id))return;
  await _markFinished(id);
  if(cosmeticUuid(cosmeticNativeActive.value?['uuid'])==id)cosmeticNativeEnded.value=id;
  try{await cosmeticNativeRequest(p,action:event);}catch(_){}
  if(cosmeticUuid(cosmeticNativeActive.value?['uuid'])==id)await finishCosmeticNative(p);
}
Future<void> finishCosmeticNative(Json p)async{
  final id=text(p['uuid']);
  await _markFinished(id);
  if(cosmeticUuid(cosmeticNativeActive.value?['uuid'])==id){await stopCosmeticNativeAudio();cosmeticNativeActive.value=null;cosmeticNativeMuted.value=false;_nativeMuteId=null;}
  await closeCosmeticSystemCall(id);
}
bool _syncingExisting=false;
DateTime? _lastExistingSync;
Future<void> syncExistingCosmeticDevices({bool force=false})async{
  if(_syncingExisting||(!force&&_lastExistingSync!=null&&DateTime.now().difference(_lastExistingSync!).inSeconds<30))return;
  _syncingExisting=true;_lastExistingSync=DateTime.now();
  try{for(final api in [CosmeticApi.guest,CosmeticApi.manager]){
    try{if(await CosmeticApi.storage.read(key:api.key)!=null)await api.sync();}catch(_){}
  }}finally{_syncingExisting=false;}
}

void applyCosmeticSystemMute(String id,bool muted){if(_nativeMuteId==id)unawaited(setCosmeticNativeMute(muted));}
Future<void> setCosmeticNativeMute(bool muted,{bool updateSystem=false})async{
  cosmeticNativeMuted.value=muted;
  try{await _nativeRoom?.localParticipant?.setMicrophoneEnabled(!muted);}catch(_){}
  final id=_nativeMuteId;
  if(updateSystem&&id!=null){try{await FlutterCallkitIncoming.muteCall(id,isMuted:muted);}catch(_){}}
}
Future<void> setCosmeticNativeSpeaker(bool speaker)async{
  try{await lk.Hardware.instance.setSpeakerphoneOn(speaker);cosmeticNativeSpeaker.value=speaker;}catch(_){}
}
Future<void> stopCosmeticNativeAudio()async{
  _nativeGeneration++;_nativePoll?.cancel();_nativePoll=null;_nativePolling=false;
  final r=_nativeRoom,l=_nativeListener;_nativeRoom=null;_nativeListener=null;
  try{await l?.dispose();}catch(_){}
  try{await r?.disconnect();await r?.dispose();}catch(_){}
  cosmeticNativeConnectedAt=null;
  cosmeticNativeAudioState.value='ended';
}
Future<void> endCosmeticNativeAudio(Json p,{bool tellServer=true})async{
  if(_nativeStopping||cosmeticUuid(cosmeticNativeActive.value?['uuid'])!=cosmeticUuid(p['uuid']))return;
  _nativeStopping=true;
  try{
    await stopCosmeticNativeAudio();
    if(tellServer){try{await cosmeticNativeRequest(p,action:'end');}catch(_){}}
    await finishCosmeticNative(p);
  }finally{_nativeStopping=false;}
}
Future<void> startCosmeticNativeAudio(Json p,Json result)async{
  // The headless Flutter engine can join after a system Answer even if no
  // Flutter screen or UIWindowScene is attached yet.
  final generation=++_nativeGeneration;
  bool valid()=>generation==_nativeGeneration&&cosmeticUuid(cosmeticNativeActive.value?['uuid'])==text(p['uuid']);
  _nativeFailures=0;cosmeticNativeConnectedAt=null;cosmeticNativeAudioState.value='connecting';cosmeticNativeSpeaker.value=true;
  _nativePoll?.cancel();
  _nativePoll=Timer.periodic(const Duration(seconds:2),(_)async{
    if(!valid()||_nativePolling)return;_nativePolling=true;
    try{
      final r=await cosmeticNativeRequest(p);
      if(!valid())return;
      _nativeFailures=0;
      if(r['state']!='accepted')await endCosmeticNativeAudio(p,tellServer:false);
    }on CosmeticError catch(e){
      if(valid()&&(e.status==403||e.status==404))await endCosmeticNativeAudio(p,tellServer:false);
      else if(valid()&&++_nativeFailures>=8)await endCosmeticNativeAudio(p);
    }catch(_){if(valid()&&++_nativeFailures>=8)await endCosmeticNativeAudio(p);}
    finally{if(valid())_nativePolling=false;}
  });
  lk.Room? r;
  try{
    var mic=await Permission.microphone.status;
    if(!mic.isGranted&&WidgetsBinding.instance.lifecycleState==AppLifecycleState.resumed)mic=await Permission.microphone.request();
    if(!valid())return;
    if(!mic.isGranted)throw StateError('microphone');
    if(Platform.isIOS){
      final session=await AudioSession.instance;
      await session.configure(AudioSessionConfiguration(
        avAudioSessionCategory:AVAudioSessionCategory.playAndRecord,
        avAudioSessionCategoryOptions:AVAudioSessionCategoryOptions.allowBluetooth|AVAudioSessionCategoryOptions.defaultToSpeaker,
        avAudioSessionMode:AVAudioSessionMode.voiceChat,
        avAudioSessionRouteSharingPolicy:AVAudioSessionRouteSharingPolicy.defaultPolicy,
      ));
    }
    if(!valid())return;
    if(text(result['url'])!='wss://call.beytei.com'||text(result['token']).isEmpty)throw StateError('credential');
    r=lk.Room();_nativeRoom=r;
    final l=r.createListener();_nativeListener=l;
    l.on<lk.ParticipantDisconnectedEvent>((_) {if(valid())unawaited(endCosmeticNativeAudio(p));});
    l.on<lk.RoomDisconnectedEvent>((_) {if(valid())unawaited(endCosmeticNativeAudio(p));});
    await r.connect(text(result['url']),text(result['token']),roomOptions:const lk.RoomOptions(adaptiveStream:true,dynacast:true,defaultAudioPublishOptions:lk.AudioPublishOptions())).timeout(const Duration(seconds:20));
    if(!valid()){try{await r.disconnect();await r.dispose();}catch(_){}return;}
    await r.localParticipant?.setMicrophoneEnabled(!cosmeticNativeMuted.value);
    if(!valid())return;
    await setCosmeticNativeSpeaker(true);
    try{await FlutterCallkitIncoming.setCallConnected(text(p['uuid']));}catch(_){}
    if(!valid())return;
    cosmeticNativeConnectedAt=DateTime.now();cosmeticNativeAudioState.value='connected';
  }catch(_){
    if(valid()){cosmeticNativeAudioState.value='failed';await endCosmeticNativeAudio(p);}
    else if(r!=null){try{await r.disconnect();await r.dispose();}catch(_){}}
  }
}

