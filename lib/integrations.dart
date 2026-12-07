import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'music.dart';
import 'updates.dart';

class IntegrationsPage extends StatefulWidget {
  const IntegrationsPage({super.key,required this.music});final Music music;
  @override State<IntegrationsPage> createState()=>_IntegrationsPageState();
}
class _IntegrationsPageState extends State<IntegrationsPage>{
  final token=TextEditingController(),backup=TextEditingController();
  late final jamendo=TextEditingController(text:widget.music.jamendoId);
  late final youtube=TextEditingController(text:widget.music.youtubeKey);
  String status='';bool busy=false;
  @override void dispose(){token.dispose();backup.dispose();jamendo.dispose();youtube.dispose();super.dispose();}
  Future<void> action(Future<void> Function() f,String success) async{if(busy)return;setState(()=>busy=true);try{await f();if(mounted)setState(()=>status=success);}catch(_){if(mounted)setState(()=>status='Operasi gagal. Periksa konfigurasi atau format data.');}finally{if(mounted)setState(()=>busy=false);}}
  Widget header(String title,String desc)=>Padding(padding:const EdgeInsets.symmetric(vertical:12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(title,style:Theme.of(context).textTheme.titleLarge),const SizedBox(height:6),Text(desc)]));
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Integrasi & backup')),body:ListView(padding:const EdgeInsets.all(18),children:[
    header('Music sources','Audius dan file pribadi dapat langsung digunakan. SWANSIC tidak meminta izin membaca notifikasi aplikasi lain.'),
    const ListTile(leading:Icon(Icons.headphones),title:Text('Audius'),subtitle:Text('Streaming independen · aktif')),
    TextField(controller:jamendo,autocorrect:false,decoration:const InputDecoration(labelText:'Jamendo Client ID (opsional)',border:OutlineInputBorder())),TextButton(onPressed:()=>openExternal(context,Uri.https('developer.jamendo.com','/v3.0')),child:const Text('Daftar Client ID Jamendo')),
    TextField(controller:youtube,obscureText:true,autocorrect:false,enableSuggestions:false,decoration:const InputDecoration(labelText:'YouTube Data API key (opsional)',border:OutlineInputBorder())),TextButton(onPressed:()=>openExternal(context,Uri.https('developers.google.com','/youtube/v3/getting-started')),child:const Text('Cara membuat API key YouTube')),
    const Text('Kunci publik API disimpan di pengaturan lokal, bukan dikirim ke GitHub. Batasi kuota dan penggunaan key di konsol penyedia. Jangan masukkan password atau client secret.'),
    FilledButton(onPressed:busy?null:()=>action(()=>widget.music.configureSources(jamendo.text,youtube.text),'Sumber musik disimpan.'),child:const Text('Simpan sumber musik')),
    const Divider(),header('Listening activity','ListenBrainz mencatat pemutaran Audius dan Jamendo. Token hanya berada di memori selama sesi.'),
    ListenableBuilder(listenable:widget.music.listenBrainz,builder:(context,_)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(widget.music.listenBrainz.status),if(widget.music.listenBrainz.connected)OutlinedButton(onPressed:widget.music.listenBrainz.disconnect,child:const Text('Putuskan ListenBrainz'))else ...[TextField(controller:token,obscureText:true,autocorrect:false,enableSuggestions:false,decoration:const InputDecoration(labelText:'Token ListenBrainz')),FilledButton(onPressed:busy?null:()=>action(()async{await widget.music.listenBrainz.connect(token.text);token.clear();},'ListenBrainz terhubung.'),child:const Text('Hubungkan'))]])),
    const Divider(),header('Backup & restore','Ekspor metadata playlist, riwayat dan favorit online. File musik lokal dan kunci API tidak termasuk; impor file lokal kembali pada perangkat baru.'),
    OutlinedButton.icon(onPressed:()=>action(()=>Clipboard.setData(ClipboardData(text:widget.music.exportBackup())),'JSON backup disalin.'),icon:const Icon(Icons.copy),label:const Text('Salin backup JSON')),
    TextField(controller:backup,minLines:2,maxLines:5,decoration:const InputDecoration(labelText:'Tempel backup JSON',border:OutlineInputBorder())),FilledButton(onPressed:busy?null:()=>action(()=>widget.music.restoreBackup(backup.text),'Library digabung.'),child:const Text('Pulihkan backup')),
    if(status.isNotEmpty)Padding(padding:const EdgeInsets.all(12),child:Text(status)),const Divider(),header('Tentang Aurora','SWANSIC adalah pemutar independen tanpa iklan tambahan. Apple MusicKit, JioSaavn, Last.fm dan Libre.fm belum terintegrasi. Tidak ada bypass iklan atau DRM. Terinspirasi dari pola UX Mochy Music; tidak menyalin kode proyek tersebut.')
  ]));
}
