import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:youtube_player_iframe/youtube_player_iframe.dart';
import 'music.dart';

String? youtubeId(String input) {
  final value=input.trim();
  final pattern=RegExp(r'^[A-Za-z0-9_-]{11}$');
  if(pattern.hasMatch(value))return value;
  final u=Uri.tryParse(value);
  if(u==null||u.scheme!='https')return null;
  String? id;
  if(u.host=='youtu.be' && u.pathSegments.length==1)id=u.pathSegments.first;
  if(['youtube.com','www.youtube.com','music.youtube.com','m.youtube.com'].contains(u.host)){
    if(u.path=='/watch')id=u.queryParameters['v'];
    if(u.pathSegments.length==2&&['shorts','embed'].contains(u.pathSegments.first))id=u.pathSegments.last;
  }
  return id!=null&&pattern.hasMatch(id)?id:null;
}
class VideoResult {
  const VideoResult(this.id,this.title,this.channel,this.image);
  final String id,title,channel,image;
}
class GlobalSearchPage extends StatefulWidget {
  const GlobalSearchPage({super.key,required this.music,this.initialQuery=''});
  final Music music;final String initialQuery;
  @override State<GlobalSearchPage> createState()=>_GlobalSearchPageState();
}
class _GlobalSearchPageState extends State<GlobalSearchPage>{
  late final input=TextEditingController(text:widget.initialQuery);
  final client=http.Client();
  List<VideoResult> results=[];
  bool busy=false;String status='';
  int generation=0;
  @override void initState(){super.initState();if(widget.initialQuery.trim().isNotEmpty&&widget.music.youtubeKey.isNotEmpty)unawaited(run());}
  @override void dispose(){generation++;client.close();input.dispose();super.dispose();}
  Future<void> playVideo(String id) async {
    await widget.music.player.pause();
    if(!mounted)return;
    await Navigator.push<void>(context,MaterialPageRoute(builder:(_)=>OfficialVideoPage(id:id)));
  }
  Future<void> run() async {
    final q=input.text.trim();if(q.isEmpty)return;
    final id=youtubeId(q);
    if(id!=null){await playVideo(id);return;}
    if(widget.music.youtubeKey.isEmpty){setState(()=>status='Masukkan YouTube Data API key di Pengaturan → Integrasi. Atau tempel link video YouTube.');return;}
    final g=++generation;setState((){busy=true;status='';results=[];});
    try{
      final r=await client.get(Uri.https('www.googleapis.com','/youtube/v3/search',{'part':'snippet','type':'video','videoCategoryId':'10','videoEmbeddable':'true','videoSyndicated':'true','maxResults':'25','regionCode':'ID','q':q,'key':widget.music.youtubeKey})).timeout(const Duration(seconds:18));
      if(r.statusCode!=200)throw Exception('HTTP ${r.statusCode}. Periksa API key atau kuota.');
      final json=jsonDecode(r.body) as Map;final found=<VideoResult>[];
      for(final item in (json['items'] as List? ?? [])){
        if(item is! Map||item['id'] is! Map||item['snippet'] is! Map)continue;
        final i='${item['id']['videoId']??''}';if(youtubeId(i)==null)continue;
        final s=item['snippet'] as Map;final thumbs=s['thumbnails'];final thumb=thumbs is Map?thumbs['medium']:null;
        found.add(VideoResult(i,'${s['title']??''}','${s['channelTitle']??''}',thumb is Map?'${thumb['url']??''}':''));
      }
      if(mounted&&g==generation)setState((){results=found;status=found.isEmpty?'Tidak ada video yang dapat disematkan.':'${found.length} hasil dari YouTube';});
    }catch(e){if(mounted&&g==generation)setState(()=>status='Pencarian YouTube gagal: $e');}
    finally{if(mounted&&g==generation)setState(()=>busy=false);}
  }
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Video musik · YouTube')),body:ListView(padding:const EdgeInsets.all(16),children:[
    const Text('Music videos',style:TextStyle(fontSize:29,fontWeight:FontWeight.w800)),const SizedBox(height:8),
    const Text('Pemutar YouTube resmi ditampilkan di SWANSIC. Video harus terlihat, iklan dan pembatasan YouTube tetap berlaku. Tidak mendukung audio-only atau pemutaran video di latar belakang.'),const SizedBox(height:18),
    TextField(controller:input,textInputAction:TextInputAction.search,onSubmitted:(_)=>run(),decoration:const InputDecoration(prefixIcon:Icon(Icons.search),labelText:'Judul lagu atau link YouTube',border:OutlineInputBorder())),const SizedBox(height:10),FilledButton.icon(onPressed:busy?null:run,icon:const Icon(Icons.play_circle_outline),label:const Text('Cari / buka video')),
    if(busy)const LinearProgressIndicator(),if(status.isNotEmpty)Padding(padding:const EdgeInsets.all(12),child:Text(status)),
    for(final v in results)Card(child:ListTile(leading:SizedBox(width:74,height:48,child:v.image.startsWith('https://')?Image.network(v.image,fit:BoxFit.cover,errorBuilder:(_,__,___)=>const Icon(Icons.ondemand_video)):const Icon(Icons.ondemand_video)),title:Text(v.title,maxLines:2,overflow:TextOverflow.ellipsis),subtitle:Text(v.channel,maxLines:1,overflow:TextOverflow.ellipsis),trailing:const Icon(Icons.play_arrow),onTap:()=>playVideo(v.id)))
  ]));
}
class OfficialVideoPage extends StatefulWidget{
  const OfficialVideoPage({super.key,required this.id});final String id;
  @override State<OfficialVideoPage> createState()=>_OfficialVideoPageState();
}
class _OfficialVideoPageState extends State<OfficialVideoPage> with WidgetsBindingObserver{
  late final controller=YoutubePlayerController.fromVideoId(videoId:widget.id,autoPlay:false,params:const YoutubePlayerParams(showFullscreenButton:false));
  @override void initState(){super.initState();WidgetsBinding.instance.addObserver(this);}
  @override void didChangeAppLifecycleState(AppLifecycleState state){if(state!=AppLifecycleState.resumed)unawaited(controller.pauseVideo());}
  @override void dispose(){WidgetsBinding.instance.removeObserver(this);unawaited(controller.close());super.dispose();}
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('YouTube · Video musik')),body:SafeArea(child:Column(children:[
    LayoutBuilder(builder:(context,limits)=>YoutubePlayer(controller:controller,aspectRatio:limits.maxWidth>=356?16/9:limits.maxWidth/200)),
    const Expanded(child:SingleChildScrollView(padding:EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('YouTube',style:TextStyle(fontSize:20,fontWeight:FontWeight.bold)),SizedBox(height:8),Text('Tekan play pada pemutar resmi. Jika video dibatasi oleh pemilik, wilayah, atau kebijakan embed, pilih video lain. Video berhenti saat halaman ditutup. YouTube memproses data sesuai kebijakan privasinya.')])))
  ])));
}
