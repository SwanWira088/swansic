import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'updates.dart';

class GlobalTrack {
  const GlobalTrack(this.title,this.artist,this.album,this.link);
  final String title,artist,album; final Uri? link;
  factory GlobalTrack.fromJson(Map j){final u=Uri.tryParse('${j['trackViewUrl']??''}');return GlobalTrack('${j['trackName']??''}','${j['artistName']??''}','${j['collectionName']??''}',u!=null&&u.scheme=='https'&&['music.apple.com','itunes.apple.com'].contains(u.host)?u:null);}
}
Uri providerSearch(String provider,String query,{String country='ID'})=>switch(provider){
  'Spotify'=>Uri.https('open.spotify.com','/search/$query'),
  'JioSaavn'=>Uri.https('www.jiosaavn.com','/search',{'query':query}),
  'YouTube Music'=>Uri.https('music.youtube.com','/search',{'q':query}),
  _=>Uri.https('music.apple.com','/${country.toLowerCase()}/search',{'term':query}),
};
class GlobalSearchPage extends StatefulWidget{
  const GlobalSearchPage({super.key,this.initialQuery=''});final String initialQuery;
  @override State<GlobalSearchPage> createState()=>_GlobalSearchPageState();
}
class _GlobalSearchPageState extends State<GlobalSearchPage>{
  late final input=TextEditingController(text:widget.initialQuery);final client=http.Client();String country='ID',query='',error='';bool busy=false;int generation=0;List<GlobalTrack> results=[];
  @override void initState(){super.initState();if(widget.initialQuery.trim().isNotEmpty)unawaited(run());}
  @override void dispose(){generation++;client.close();input.dispose();super.dispose();}
  Future<void> run() async{final q=input.text.trim();if(q.isEmpty)return;final g=++generation;setState((){query=q;busy=true;error='';results=[];});try{final r=await client.get(Uri.https('itunes.apple.com','/search',{'term':q,'country':country,'media':'music','entity':'song','limit':'100'})).timeout(const Duration(seconds:18));if(r.statusCode!=200)throw Exception('HTTP ${r.statusCode}');final data=jsonDecode(r.body)['results'] as List;final found=data.whereType<Map>().map(GlobalTrack.fromJson).where((t)=>t.title.isNotEmpty).toList();if(mounted&&g==generation)setState(()=>results=found);}catch(e){if(mounted&&g==generation)setState(()=>error='Katalog tidak dapat dimuat. Kamu tetap bisa membuka platform resmi.');}finally{if(mounted&&g==generation)setState(()=>busy=false);}}
  Widget links(String q, {Uri? apple})=>Wrap(spacing:8,runSpacing:8,children:[for(final p in ['Spotify','Apple Music','YouTube Music','JioSaavn'])OutlinedButton.icon(onPressed:()=>openExternal(context,p=='Apple Music'&&apple!=null?apple:providerSearch(p,q,country:country)),icon:const Icon(Icons.open_in_new,size:16),label:Text(p))]);
  void detail(GlobalTrack t)=>showModalBottomSheet<void>(context:context,isScrollControlled:true,builder:(ctx)=>SafeArea(child:SingleChildScrollView(padding:const EdgeInsets.all(24),child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisSize:MainAxisSize.min,children:[Text(t.title,style:Theme.of(ctx).textTheme.headlineSmall),Text(t.artist),const SizedBox(height:8),Text(t.album),const SizedBox(height:16),const Text('Putar melalui aplikasi atau situs resmi. Akses mengikuti akun dan wilayah masing-masing platform.'),const SizedBox(height:12),links('${t.title} ${t.artist}',apple:t.link)]))));
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Global Search')),body:ListView(padding:const EdgeInsets.all(16),children:[const Text('Temukan lagu Indonesia dan internasional',style:TextStyle(fontSize:23,fontWeight:FontWeight.bold)),const SizedBox(height:8),const Text('Metadata katalog iTunes. Lagu di sini bukan stream langsung SWANSIC.'),const SizedBox(height:16),TextField(controller:input,textInputAction:TextInputAction.search,onSubmitted:(_)=>run(),decoration:InputDecoration(labelText:'Judul, artis atau album',border:const OutlineInputBorder(),suffixIcon:IconButton(onPressed:run,icon:const Icon(Icons.search)))),const SizedBox(height:8),Wrap(spacing:8,children:[for(final c in ['ID','US','GB','JP','KR'])ChoiceChip(label:Text(c),selected:country==c,onSelected:(_){setState(()=>country=c);if(input.text.trim().isNotEmpty)unawaited(run());})]),const SizedBox(height:8),FilledButton(onPressed:run,child:const Text('Cari musik global')),if(query.isNotEmpty)...[const SizedBox(height:16),const Text('Cari di platform resmi'),links(query),const SizedBox(height:16)],if(busy)const LinearProgressIndicator(),if(error.isNotEmpty)Text(error),if(!busy&&query.isNotEmpty&&error.isEmpty)Text('${results.length} hasil katalog · $country'),for(final t in results)Card(child:ListTile(leading:const Icon(Icons.music_note),title:Text(t.title,maxLines:2,overflow:TextOverflow.ellipsis),subtitle:Text('${t.artist} · ${t.album}',maxLines:2,overflow:TextOverflow.ellipsis),trailing:const Icon(Icons.open_in_new),onTap:()=>detail(t)))]));
}
