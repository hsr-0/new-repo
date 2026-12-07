import 'dart:async';
import 'package:flutter/material.dart';
import 'package:livekit_client/livekit_client.dart' as lk;
import 'package:permission_handler/permission_handler.dart';
import 'package:uuid/uuid.dart';
import 'api.dart';
import 'cosmetic_page.dart';
import 'ops_inbox.dart';
import 'native_calls.dart';
import 'package:flutter_ringtone_player/flutter_ringtone_player.dart';
import 'package:vibration/vibration.dart';
import 'dart:io';
import 'package:audio_session/audio_session.dart';

bool _callOpen=false, _startingCall=false;
bool get cosmeticLocalCallIsOpen=>_callOpen||_startingCall;
bool get cosmeticCallIsOpen=>cosmeticLocalCallIsOpen||cosmeticNativeBusy;
Future<void> checkIncoming(BuildContext context,CosmeticApi api,{int callId=0})async{
  if(cosmeticCallIsOpen||!context.mounted)return;
  try{final result=await api.get('/calls',query:callId>0?{'id':'$callId'}:null);final calls=callId>0?[result]:rows(result['items']);final candidates=calls.where((c)=>c['incoming']==true&&c['state']=='ringing'&&!['queued','sending','sent','unknown'].contains(c['native_delivery']));if(candidates.isNotEmpty&&context.mounted&&!_callOpen)await _openCall(context,api,candidates.first);}catch(_){}
}
Future<void> startCosmeticCall(BuildContext context,CosmeticApi api,int visitorId)async{
  if(cosmeticCallIsOpen)return;
  _startingCall=true;
  try{final result=await api.post('/calls',{'visitor_id':visitorId});if(context.mounted)await _openCall(context,api,result);}catch(e){if(context.mounted)cosmeticToast(context,e);}finally{_startingCall=false;}
}
Future<void> _openCall(BuildContext context,CosmeticApi api,Json call)async{
  if(_callOpen||cosmeticNativeBusy)return;_callOpen=true;
  try{await Navigator.push(context,MaterialPageRoute(builder:(_)=>CosmeticCall(api:api,initial:call)));}finally{_callOpen=false;}
}
class CosmeticChat extends StatefulWidget {
  final CosmeticApi api;final int visitorId;final bool active,embedded;
  const CosmeticChat({super.key,required this.api,this.visitorId=0,this.active=true,this.embedded=false});
  @override State<CosmeticChat> createState()=>_CosmeticChatState();
}
class _CosmeticChatState extends State<CosmeticChat> {
  final input=TextEditingController(),scroll=ScrollController();List<Json> messages=[];Timer? timer;bool busy=false,sending=false,loaded=false;String? draftKey,draftText,loadError;Json? contact;int readWatermark=0;bool markingRead=false;int generation=0;
  @override void initState(){super.initState();if(widget.active){load();unawaited(loadContact());}timer=Timer.periodic(const Duration(seconds:4),(_){if(mounted&&widget.active&&ModalRoute.of(context)?.isCurrent==true&&WidgetsBinding.instance.lifecycleState==AppLifecycleState.resumed){unawaited(load(quiet:true));unawaited(checkIncoming(context,widget.api));}});}
  @override void didUpdateWidget(covariant CosmeticChat old){super.didUpdateWidget(old);if(widget.visitorId!=old.visitorId){generation++;messages=[];loaded=false;loadError=null;contact=null;readWatermark=0;busy=false;load();unawaited(loadContact());}else if(!old.active&&widget.active){load();unawaited(loadContact());}}
  Future<void> loadContact()async{if(!widget.api.isManager)return;final visitor=widget.visitorId,g=generation;try{final r=await widget.api.get('/manager/conversations/contact',query:{'visitor_id':visitor.toString()});if(mounted&&g==generation&&visitor==widget.visitorId)setState(()=>contact=r);}catch(_) {}}
  Future<void> markRead()async{if(!widget.api.isManager||!mounted||!widget.active||markingRead||ModalRoute.of(context)?.isCurrent!=true||WidgetsBinding.instance.lifecycleState!=AppLifecycleState.resumed)return;final id=messages.where((m)=>m['sender']=='guest').fold<int>(0,(n,m)=>integer(m['id'])>n?integer(m['id']):n);if(id<=readWatermark)return;final g=generation;markingRead=true;try{await widget.api.post('/manager/conversations/read',{'visitor_id':widget.visitorId,'message_id':id});if(mounted&&g==generation)readWatermark=id;}catch(_){}finally{markingRead=false;}}
  Future<void> load({bool quiet=false})async{
    if(busy)return;busy=true;final g=generation;if(mounted&&!quiet)setState((){});
    try{
      final r=await widget.api.get('/messages',query:{'visitor_id':widget.visitorId.toString(),if(messages.isNotEmpty)'after':text(messages.last['id'])});
      final incoming=rows(r['items']);if(!mounted||g!=generation)return;
      setState((){loaded=true;loadError=null;if(incoming.isNotEmpty)messages=[...messages,...incoming];});
      WidgetsBinding.instance.addPostFrameCallback((_){if(!mounted||g!=generation)return;if(incoming.isNotEmpty&&scroll.hasClients)scroll.jumpTo(scroll.position.maxScrollExtent);unawaited(markRead());});
    }catch(_){if(mounted&&g==generation)setState(()=>loadError='تعذر الاتصال بالمحادثة مؤقتاً.');}
    finally{if(g==generation){busy=false;if(mounted)setState((){});}}
  }
  Future<void> send()async{final msg=input.text.trim();if(msg.isEmpty||sending)return;setState(()=>sending=true);if(draftText!=msg){draftText=msg;draftKey=const Uuid().v4();}try{await widget.api.post('/messages',{'visitor_id':widget.visitorId,'body':msg,'client_key':draftKey});input.clear();draftKey=null;draftText=null;await load();}catch(e){if(mounted)cosmeticToast(context,e);}finally{if(mounted)setState(()=>sending=false);}}
  @override void dispose(){timer?.cancel();input.dispose();scroll.dispose();super.dispose();}
  @override Widget build(BuildContext context){final me=widget.api.isManager?'manager':'guest';final title=widget.api.isManager?'محادثة الزبون':'تواصل مع خبيرة العناية';final body=Column(children:[if(widget.api.isManager)Padding(padding:const EdgeInsets.fromLTRB(10,8,10,4),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[if(text(contact?['name']).isNotEmpty)Text(text(contact?['name']),style:const TextStyle(fontWeight:FontWeight.bold)),if(text(contact?['phone']).isNotEmpty)Text(text(contact?['phone'])),CosmeticContactActions(api:widget.api,visitor:widget.visitorId,phone:text(contact?['phone']),includeChat:false)])),if(busy&&!loaded)const LinearProgressIndicator(),if(loadError!=null)ListTile(leading:const Icon(Icons.cloud_off_outlined),title:Text(loadError!),trailing:TextButton(onPressed:busy?null:()=>load(),child:const Text('إعادة المحاولة'))),if(loaded&&messages.isEmpty&&loadError==null)const Padding(padding:EdgeInsets.all(12),child:Text('أهلاً بك، اكتبي سؤالك لخبيرة العناية.')),if(widget.embedded&&!widget.api.isManager)ListTile(title:Text(title,style:const TextStyle(fontWeight:FontWeight.bold)),trailing:IconButton(tooltip:'اتصال مجاني',onPressed:()=>startCosmeticCall(context,widget.api,widget.visitorId),icon:const Icon(Icons.call,color:cosmeticBlue))),Expanded(child:ListView.builder(controller:scroll,padding:const EdgeInsets.all(12),itemCount:messages.length,itemBuilder:(c,i){final m=messages[i],mine=m['sender']==me;return Align(alignment:mine?Alignment.centerRight:Alignment.centerLeft,child:Container(constraints:const BoxConstraints(maxWidth:320),margin:const EdgeInsets.symmetric(vertical:4),padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:mine?cosmeticBlue:Theme.of(context).colorScheme.surfaceContainerHighest,borderRadius:BorderRadius.circular(16)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(text(m['body']),style:TextStyle(color:mine?Colors.white:null)),Text(text(m['created']),style:TextStyle(fontSize:10,color:mine?Colors.white70:Colors.grey))])));})),SafeArea(top:false,child:Padding(padding:const EdgeInsets.all(8),child:Row(children:[Expanded(child:TextField(controller:input,enabled:!sending,maxLength:1000,maxLines:3,minLines:1,decoration:const InputDecoration(hintText:'اكتب رسالتك...',counterText:'',border:OutlineInputBorder()))),IconButton(onPressed:sending?null:send,icon:const Icon(Icons.send,color:cosmeticBlue))]))) ]);return widget.embedded?body:rtl(Scaffold(appBar:AppBar(title:Text(title),actions:[if(!widget.api.isManager)IconButton(onPressed:()=>startCosmeticCall(context,widget.api,widget.visitorId),icon:const Icon(Icons.call))]),body:body));}
}
class CosmeticCall extends StatefulWidget {
  final CosmeticApi api;final Json initial;
  const CosmeticCall({super.key,required this.api,required this.initial});
  @override State<CosmeticCall> createState()=>_CosmeticCallState();
}
class _CosmeticCallState extends State<CosmeticCall>{
  late Json call;Timer? timer,toneTimer,clockTimer,remoteTimeout;lk.Room? room;lk.EventsListener<lk.RoomEvent>? roomListener;bool speaker=true;
  bool joining=false,muted=false,closing=false,polling=false,acting=false,connected=false,ringingTone=false;
  String? error;DateTime? connectedAt;int elapsed=0,failedPolls=0;
  int get id=>integer(call['id']);String get state=>text(call['state']);
  bool get incoming=>call['incoming']==true;
  bool get terminal=>['ended','declined','missed'].contains(state);
  @override void initState(){
    super.initState();call=widget.initial;
    timer=Timer.periodic(const Duration(seconds:2),(_)=>unawaited(poll()));
    if(state=='accepted')unawaited(join());else unawaited(startTone());
    unawaited(poll());
  }
  Future<void> startTone()async{
    // Native incoming ringtone belongs to CallKit/Android. Only the old
    // in-app fallback and outgoing ringback use local tones.
    if(state!='ringing'||ringingTone||closing)return;
    ringingTone=true;
    Future<void> beep()async{
      if(!ringingTone||closing||state!='ringing')return;
      try{
        if(incoming){
          if(Platform.isAndroid)await FlutterRingtonePlayer().playRingtone(looping:true,asAlarm:false);
          else await FlutterRingtonePlayer().playRingtone(looping:false,asAlarm:false);
          if(!closing&&ringingTone&&(await Vibration.hasVibrator())==true)await Vibration.vibrate(duration:450);
        }else{
          // Do not bypass the device's silent mode.
          await FlutterRingtonePlayer().playNotification(looping:false,asAlarm:false);
        }
      }catch(_){}
    }
    unawaited(beep());
    toneTimer=Timer.periodic(const Duration(seconds:3),(_)=>unawaited(beep()));
  }
  Future<void> stopTone()async{
    final was=ringingTone;ringingTone=false;toneTimer?.cancel();toneTimer=null;
    if(!was)return;
    try{await FlutterRingtonePlayer().stop();}catch(_){}
    if(incoming){try{await Vibration.cancel();}catch(_){}}
  }
  Future<Json> serverAction(String a)=>widget.api.post('/calls/$id',{'action':a});
  Future<void> poll()async{
    if(polling||closing)return;polling=true;
    try{
      final r=await widget.api.get('/calls',query:{'id':'$id'});
      if(!mounted||closing)return;
      failedPolls=0;
      setState(()=>call={...call,...r});
      if(state!='ringing')await stopTone();
      if(state=='accepted'&&room==null&&!joining)unawaited(join());
      if(terminal)await finish();
    }catch(e){
      if(!mounted||closing)return;
      failedPolls++;
      if(e is CosmeticError&&(e.status==404||e.status==403)){await finish();return;}
      final limit=integer(call['expires_at']);
      if(state=='ringing'&&limit>0&&DateTime.now().millisecondsSinceEpoch~/1000>=limit){await finish();return;}
      if(failedPolls>=8&&state=='accepted'){
        setState(()=>error='انقطع الاتصال. حاول الاتصال مرة أخرى.');
        try{await serverAction('end');}catch(_){}
        await finish();
      }
    }finally{polling=false;}
  }
  Future<void> join()async{
    if(joining||room!=null||closing||state!='accepted')return;joining=true;await stopTone();
    lk.Room? r;
    try{
      if(!(await Permission.microphone.request()).isGranted)throw CosmeticError('microphone','يلزم السماح بالميكروفون لإجراء الاتصال.',400);
      if(!mounted||closing)return;
      // Renew the scoped LiveKit credential on a restored native call.
      final fresh=await widget.api.get('/calls',query:{'id':'$id'});
      if(!mounted||closing)return;
      if(fresh['state']!='accepted'){await finish();return;}
      setState(()=>call={...call,...fresh});
      if(text(call['url'])!='wss://call.beytei.com'||text(call['token']).isEmpty)throw CosmeticError('call_unavailable','الاتصال غير متاح.',503);
      if(Platform.isIOS){
        final audio=await AudioSession.instance;
        await audio.configure(AudioSessionConfiguration(
          avAudioSessionCategory:AVAudioSessionCategory.playAndRecord,
          avAudioSessionCategoryOptions:AVAudioSessionCategoryOptions.allowBluetooth|AVAudioSessionCategoryOptions.defaultToSpeaker,
          avAudioSessionMode:AVAudioSessionMode.voiceChat,
          avAudioSessionRouteSharingPolicy:AVAudioSessionRouteSharingPolicy.defaultPolicy,
        ));
      }
      if(!mounted||closing)return;
      r=lk.Room();room=r;
      final listener=r.createListener();roomListener=listener;
      listener.on<lk.ParticipantConnectedEvent>((_) {if(mounted&&!closing)remoteConnected();});
      listener.on<lk.ParticipantDisconnectedEvent>((_) {if(!closing)unawaited(remoteEnded());});
      listener.on<lk.RoomDisconnectedEvent>((_) {if(!closing)unawaited(remoteEnded());});
      await r.connect(text(call['url']),text(call['token']),roomOptions:const lk.RoomOptions()).timeout(const Duration(seconds:20));
      if(closing||!mounted){try{await r.disconnect();await r.dispose();}catch(_){}return;}
      await r.localParticipant?.setMicrophoneEnabled(!muted);
      try{await lk.Hardware.instance.setSpeakerphoneOn(speaker);}catch(_){}
      if(!mounted||closing)return;
      if(r.remoteParticipants.isNotEmpty)remoteConnected();
      else {remoteTimeout?.cancel();remoteTimeout=Timer(const Duration(seconds:30),(){if(!closing&&!connected)unawaited(remoteEnded());});}
    }catch(_){
      if(!closing&&mounted)setState(()=>error='تعذر الاتصال الصوتي. تحقق من الميكروفون والإنترنت.');
      try{await r?.disconnect();await r?.dispose();}catch(_){}
      if(identical(room,r))room=null;
      try{await serverAction('end');}catch(_){}
      if(mounted&&!closing){await Future<void>.delayed(const Duration(milliseconds:650));await finish();}
    }finally{joining=false;}
  }
  void remoteConnected(){
    if(!mounted||closing||connected)return;
    remoteTimeout?.cancel();connectedAt=DateTime.now();setState(()=>connected=true);
    clockTimer=Timer.periodic(const Duration(seconds:1),(_){if(mounted&&connectedAt!=null&&!closing)setState(()=>elapsed=DateTime.now().difference(connectedAt!).inSeconds);});
  }
  Future<void> remoteEnded()async{if(closing)return;try{await serverAction('end');}catch(_){}await finish();}
  Future<void> setSpeaker(bool v)async{try{await lk.Hardware.instance.setSpeakerphoneOn(v);if(mounted&&!closing)setState(()=>speaker=v);}catch(_){}}
  Future<void> setMuted(bool v)async{
    if(closing)return;
    try{await room?.localParticipant?.setMicrophoneEnabled(!v);if(mounted)setState(()=>muted=v);}catch(_){}
  }
  Future<void> action(String a)async{
    if(acting||closing)return;setState(()=>acting=true);
    try{
      final r=await serverAction(a);
      if(!mounted||closing)return;
      setState(()=>call={...call,...r});
      if(a=='accept'&&state=='accepted')await join();else if(a!='accept'||terminal)await finish();
    }catch(e){
      if(a=='end'||a=='decline')await finish();
      else if(mounted)cosmeticToast(context,e);
    }finally{if(mounted&&!closing)setState(()=>acting=false);}
  }
  Future<void> closeLocal()async{
    if(closing)return;closing=true;timer?.cancel();clockTimer?.cancel();remoteTimeout?.cancel();
    await stopTone();final l=roomListener,r=room;roomListener=null;room=null;try{await l?.dispose();}catch(_){}try{await r?.disconnect();await r?.dispose();}catch(_){}
  }
  Future<void> finish()async{
    if(closing)return;
    await closeLocal();
    if(mounted)Navigator.of(context).pop();
  }
  @override void dispose(){
    if(!closing){unawaited(serverAction('end').then<void>((_){}).catchError((_){ }));unawaited(closeLocal());}
    super.dispose();
  }
  String get duration=>'${(elapsed~/60).toString().padLeft(2,'0')}:${(elapsed%60).toString().padLeft(2,'0')}';
  String get statusLabel=>error??(state=='ringing'?(incoming?'اتصال وارد':'جاري الاتصال...'):state=='accepted'?(connected?'متصل • '+duration:'جاري فتح الصوت...'):state=='missed'?'لم يتم الرد':state=='declined'?'تم رفض الاتصال':'انتهى الاتصال');
  @override Widget build(BuildContext context)=>rtl(Scaffold(
    backgroundColor:const Color(0xff102536),
    body:SafeArea(child:Column(children:[
      const SizedBox(height:28),const Text('منصة بيتي',style:TextStyle(color:Colors.white70,fontSize:16)),
      const Spacer(),
      const CircleAvatar(radius:58,backgroundColor:cosmeticBlue,child:Icon(Icons.spa_outlined,size:52,color:Colors.white)),
      const SizedBox(height:24),
      Text(widget.api.isManager?'زبون الكوزمتك':'خبيرة العناية',style:const TextStyle(color:Colors.white,fontSize:26,fontWeight:FontWeight.bold)),
      const SizedBox(height:9),Text(statusLabel,textAlign:TextAlign.center,style:const TextStyle(color:Colors.white70,fontSize:17)),
      const Spacer(),
      if(state=='accepted'&&connected)OutlinedButton.icon(
        style:OutlinedButton.styleFrom(foregroundColor:Colors.white,side:const BorderSide(color:Colors.white54)),
        onPressed:acting?null:()=>setMuted(!muted),
        icon:Icon(muted?Icons.mic_off:Icons.mic),label:Text(muted?'تشغيل الميكروفون':'كتم الميكروفون')),
      if(state=='accepted'&&room!=null)OutlinedButton.icon(style:OutlinedButton.styleFrom(foregroundColor:Colors.white),onPressed:()=>setSpeaker(!speaker),icon:Icon(speaker?Icons.volume_up:Icons.hearing),label:Text(speaker?'إلغاء مكبر الصوت':'مكبر الصوت')),
      const SizedBox(height:18),
      Row(mainAxisAlignment:MainAxisAlignment.spaceEvenly,children:[
        Column(children:[FloatingActionButton(heroTag:null,onPressed:acting?null:()=>action(state=='ringing'&&incoming?'decline':'end'),backgroundColor:Colors.red,foregroundColor:Colors.white,child:const Icon(Icons.call_end)),const SizedBox(height:8),const Text('إنهاء',style:TextStyle(color:Colors.white))]),
        if(state=='ringing'&&incoming)Column(children:[FloatingActionButton(heroTag:null,onPressed:acting?null:()=>action('accept'),backgroundColor:Colors.green,foregroundColor:Colors.white,child:const Icon(Icons.call)),const SizedBox(height:8),const Text('رد',style:TextStyle(color:Colors.white))]),
      ]),const SizedBox(height:36),
    ])),
  ));
}


/// The native call has a process-owned audio session: this screen is just
/// presentation, not the owner of the room or the call's lifetime.
class CosmeticNativeCallView extends StatefulWidget{
  final Json payload;
  const CosmeticNativeCallView({super.key,required this.payload});
  @override State<CosmeticNativeCallView> createState()=>_CosmeticNativeCallViewState();
}
class _CosmeticNativeCallViewState extends State<CosmeticNativeCallView>{
  Timer? timer;bool ending=false;
  @override void initState(){
    super.initState();
    cosmeticNativeAudioState.addListener(changed);cosmeticNativeMuted.addListener(changed);cosmeticNativeSpeaker.addListener(changed);
    timer=Timer.periodic(const Duration(seconds:1),(_)=>changed());
  }
  void changed(){if(mounted)setState((){});}
  Future<void> end()async{if(ending)return;setState(()=>ending=true);await endCosmeticNativeAudio(widget.payload);}
  @override void dispose(){timer?.cancel();cosmeticNativeAudioState.removeListener(changed);cosmeticNativeMuted.removeListener(changed);cosmeticNativeSpeaker.removeListener(changed);super.dispose();}
  @override Widget build(BuildContext context){
    final connected=cosmeticNativeAudioState.value=='connected';
    final elapsed=cosmeticNativeConnectedAt==null?0:DateTime.now().difference(cosmeticNativeConnectedAt!).inSeconds;
    final duration='${(elapsed~/60).toString().padLeft(2,'0')}:${(elapsed%60).toString().padLeft(2,'0')}';
    final muted=cosmeticNativeMuted.value,speaker=cosmeticNativeSpeaker.value;
    return rtl(Scaffold(backgroundColor:const Color(0xff102536),body:SafeArea(child:Column(children:[
      const SizedBox(height:28),const Text('منصة بيتي',style:TextStyle(color:Colors.white70,fontSize:16)),const Spacer(),
      const CircleAvatar(radius:58,backgroundColor:cosmeticBlue,child:Icon(Icons.spa_outlined,color:Colors.white,size:52)),const SizedBox(height:24),
      Text(widget.payload['target_role']=='manager'?'زبون الكوزمتك':'خبيرة العناية',style:const TextStyle(fontSize:26,color:Colors.white,fontWeight:FontWeight.bold)),
      const SizedBox(height:9),Text(ending?'جاري إنهاء الاتصال...':connected?'متصل • '+duration:'جاري فتح الصوت...',style:const TextStyle(color:Colors.white70,fontSize:17)),const Spacer(),
      if(connected)Wrap(spacing:12,runSpacing:8,alignment:WrapAlignment.center,children:[
        OutlinedButton.icon(style:OutlinedButton.styleFrom(foregroundColor:Colors.white),onPressed:ending?null:()=>setCosmeticNativeMute(!muted,updateSystem:true),icon:Icon(muted?Icons.mic_off:Icons.mic),label:Text(muted?'تشغيل الميكروفون':'كتم الميكروفون')),
        OutlinedButton.icon(style:OutlinedButton.styleFrom(foregroundColor:Colors.white),onPressed:ending?null:()=>setCosmeticNativeSpeaker(!speaker),icon:Icon(speaker?Icons.volume_up:Icons.hearing),label:const Text('مكبر الصوت')),
      ]),
      const SizedBox(height:20),
      FloatingActionButton(heroTag:null,backgroundColor:Colors.red,foregroundColor:Colors.white,onPressed:ending?null:end,child:const Icon(Icons.call_end)),
      const SizedBox(height:8),const Text('إنهاء الاتصال',style:TextStyle(color:Colors.white)),const SizedBox(height:36),
    ]))));
  }
}
