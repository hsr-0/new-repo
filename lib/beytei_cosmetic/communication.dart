import 'dart:async';
import 'package:flutter/material.dart';
import 'package:livekit_client/livekit_client.dart' as lk;
import 'package:permission_handler/permission_handler.dart';
import 'package:uuid/uuid.dart';
import 'api.dart';
import 'cosmetic_page.dart';
import 'ops_inbox.dart';

bool _callOpen=false;
Future<void> checkIncoming(BuildContext context,CosmeticApi api,{int callId=0})async{
  if(_callOpen||!context.mounted)return;
  try{final result=await api.get('/calls',query:callId>0?{'id':'$callId'}:null);final calls=callId>0?[result]:rows(result['items']);final candidates=calls.where((c)=>c['incoming']==true&&c['state']=='ringing');if(candidates.isNotEmpty&&context.mounted&&!_callOpen)await _openCall(context,api,candidates.first);}catch(_){}
}
Future<void> startCosmeticCall(BuildContext context,CosmeticApi api,int visitorId)async{
  if(_callOpen)return;
  try{final result=await api.post('/calls',{'visitor_id':visitorId});if(context.mounted)await _openCall(context,api,result);}catch(e){if(context.mounted)cosmeticToast(context,e);}
}
Future<void> _openCall(BuildContext context,CosmeticApi api,Json call)async{
  if(_callOpen)return;_callOpen=true;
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
  final CosmeticApi api;final Json initial;const CosmeticCall({super.key,required this.api,required this.initial});
  @override State<CosmeticCall> createState()=>_CosmeticCallState();
}
class _CosmeticCallState extends State<CosmeticCall>{
  late Json call;Timer? timer;lk.Room? room;bool joining=false,muted=false,closing=false,polling=false;String? error;
  int get id=>integer(call['id']);String get state=>text(call['state']);
  @override void initState(){super.initState();call=widget.initial;timer=Timer.periodic(const Duration(seconds:2),(_)=>poll());unawaited(poll());}
  Future<void> poll()async{if(polling||closing)return;polling=true;try{final r=await widget.api.get('/calls',query:{'id':'$id'});if(!mounted||closing)return;setState(()=>call=r);if(state=='accepted'&&room==null&&!joining)unawaited(join());if(['ended','declined','missed'].contains(state)){await closeLocal();if(mounted)Navigator.pop(context);}}catch(_){}finally{polling=false;}}
  Future<void> join()async{if(joining||room!=null||closing)return;joining=true;try{if(!(await Permission.microphone.request()).isGranted)throw CosmeticError('microphone','يلزم السماح بالميكروفون لإجراء الاتصال.',400);if(!mounted||closing)return;final r=lk.Room();room=r;await r.connect(text(call['url']),text(call['token']),roomOptions:const lk.RoomOptions()).timeout(const Duration(seconds:20));if(closing||!mounted){await r.disconnect();return;}await r.localParticipant?.setMicrophoneEnabled(true);if(mounted)setState((){});}catch(e){if(mounted)setState(()=>error='تعذر الاتصال الصوتي. تحقق من الميكروفون والإنترنت.');try{await room?.disconnect();}catch(_){}room=null;}finally{joining=false;}}
  Future<void> action(String a)async{try{final r=await widget.api.post('/calls/$id',{'action':a});if(mounted)setState(()=>call=r);if(a=='accept'){await join();}else{await closeLocal();if(mounted)Navigator.pop(context);}}catch(e){if(a=='end'||a=='decline'){await closeLocal();if(mounted)Navigator.pop(context);}else if(mounted)cosmeticToast(context,e);}}
  Future<void> closeLocal()async{closing=true;timer?.cancel();final r=room;room=null;try{await r?.disconnect();await r?.dispose();}catch(_){}}
  @override void dispose(){if(!closing){unawaited(widget.api.post('/calls/$id',{'action':'end'}).then<void>((_){}).catchError((_){ }));unawaited(closeLocal());}super.dispose();}
  @override Widget build(BuildContext context)=>rtl(Scaffold(appBar:AppBar(title:const Text('اتصال الكوزمتك'),automaticallyImplyLeading:false),body:Center(child:Padding(padding:const EdgeInsets.all(20),child:Column(mainAxisSize:MainAxisSize.min,children:[const CircleAvatar(radius:52,backgroundColor:cosmeticBlue,child:Icon(Icons.spa,size:48,color:Colors.white)),const SizedBox(height:18),Text(widget.api.isManager?'زبون الكوزمتك':'خبيرة العناية',style:const TextStyle(fontSize:24,fontWeight:FontWeight.bold)),Text(error??(state=='ringing'?(call['incoming']==true?'اتصال وارد':'جاري الاتصال...'):state=='accepted'?(room!=null&&!joining?'متصل':'جاري فتح الصوت...'):state)),const SizedBox(height:20),if(state=='ringing'&&call['incoming']==true)FilledButton.icon(onPressed:()=>action('accept'),icon:const Icon(Icons.call),label:const Text('رد')),if(state=='accepted'&&room!=null)OutlinedButton.icon(onPressed:()async{try{await room?.localParticipant?.setMicrophoneEnabled(muted);if(mounted)setState(()=>muted=!muted);}catch(e){if(mounted)cosmeticToast(context,e);}},icon:Icon(muted?Icons.mic_off:Icons.mic),label:Text(muted?'تشغيل الميكروفون':'كتم الميكروفون')),FilledButton.icon(style:FilledButton.styleFrom(backgroundColor:Colors.red),onPressed:()=>action(state=='ringing'&&call['incoming']==true?'decline':'end'),icon:const Icon(Icons.call_end),label:const Text('إنهاء الاتصال'))])))));
}
