import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'music.dart';
import 'updates.dart';

const _channel=MethodChannel('com.swan.swansic/updater');
class IntegrationsPage extends StatefulWidget {
  const IntegrationsPage({super.key,required this.music});final Music music;
  @override State<IntegrationsPage> createState()=>_IntegrationsPageState();
}
class _IntegrationsPageState extends State<IntegrationsPage> with WidgetsBindingObserver {
  final token=TextEditingController();final backup=TextEditingController();
  Timer? timer;List<Map<dynamic,dynamic>> sessions=[];
  String mediaStatus='Aktifkan akses untuk melihat sesi dari aplikasi musik resmi.',message='';bool busy=false,loadingSessions=false;
  @override void initState(){super.initState();WidgetsBinding.instance.addObserver(this);unawaited(refreshSessions());timer=Timer.periodic(const Duration(seconds:3),(_)=>refreshSessions());}
  @override void didChangeAppLifecycleState(AppLifecycleState state){if(state==AppLifecycleState.resumed)unawaited(refreshSessions());}
  @override void dispose(){timer?.cancel();WidgetsBinding.instance.removeObserver(this);token.dispose();backup.dispose();super.dispose();}
  Future<void> refreshSessions() async {
    if(loadingSessions)return;loadingSessions=true;
    try{final items=await _channel.invokeListMethod<dynamic>('sessions')??[];if(mounted)setState((){sessions=items.whereType<Map>().toList();mediaStatus=sessions.isEmpty?'Belum ada sesi musik resmi aktif. Putar lagu di aplikasi penyedia terlebih dahulu.':'Sesi musik aktif';});}
    catch(_){if(mounted)setState((){sessions=[];mediaStatus='Akses notifikasi belum diberikan atau sesi media tidak dapat dibaca.';});}
    finally{loadingSessions=false;}
  }
  Future<void> control(Map s,String cmd) async {try{if(cmd=='play'&&widget.music.player.playing)await widget.music.player.pause();await _channel.invokeMethod('control',{'package':s['package'],'command':cmd});await refreshSessions();}catch(e){if(mounted)setState(()=>message='Kontrol tidak tersedia: $e');}}
  Future<void> connect()async{if(busy)return;setState(()=>busy=true);try{await widget.music.listenBrainz.connect(token.text);if(mounted){token.clear();setState(()=>message='ListenBrainz terhubung.');}}catch(_){if(mounted)setState(()=>message='Token tidak valid atau koneksi gagal.');}finally{if(mounted)setState(()=>busy=false);}}
  Future<void> restore()async{try{await widget.music.restoreBackup(backup.text);if(mounted)setState(()=>message='Backup berhasil digabung dengan library.');}catch(_){if(mounted)setState(()=>message='Backup tidak valid atau penyimpanan gagal.');}}
  Widget link(String title,String subtitle,String url)=>ListTile(title:Text(title),subtitle:Text(subtitle),trailing:const Icon(Icons.open_in_new),onTap:()=>openExternal(context,Uri.parse(url)));
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Integrasi & backup')),body:ListView(padding:const EdgeInsets.all(16),children:[
    Text('Universal remote',style:Theme.of(context).textTheme.headlineSmall),const SizedBox(height:8),const Text('Kontrol media dari aplikasi resmi yang terpasang. Audio, iklan, akun dan pembatasan tetap ditangani oleh penyedia. SWANSIC tidak membaca atau menyimpan isi notifikasi.'),const SizedBox(height:8),FilledButton.icon(onPressed:()async{try{await _channel.invokeMethod('mediaPermission');}catch(_){if(mounted)setState(()=>message='Pengaturan akses tidak tersedia.');}},icon:const Icon(Icons.settings),label:const Text('Atur akses notifikasi Android')),Text(mediaStatus),
    for(final s in sessions)Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('${s['provider']}',style:Theme.of(context).textTheme.labelLarge),Text('${s['title']}',maxLines:2,overflow:TextOverflow.ellipsis),Text('${s['artist']}',maxLines:1,overflow:TextOverflow.ellipsis),Wrap(spacing:8,children:[IconButton(tooltip:'Sebelumnya',onPressed:()=>control(s,'previous'),icon:const Icon(Icons.skip_previous)),IconButton(tooltip:s['playing']==true?'Jeda':'Putar',onPressed:()=>control(s,s['playing']==true?'pause':'play'),icon:Icon(s['playing']==true?Icons.pause:Icons.play_arrow)),IconButton(tooltip:'Selanjutnya',onPressed:()=>control(s,'next'),icon:const Icon(Icons.skip_next))])]))),
    link('YouTube Music','Buka penyedia resmi','https://music.youtube.com/'),link('Apple Music','Buka penyedia resmi; MusicKit belum terintegrasi','https://music.apple.com/id/'),link('JioSaavn','Buka penyedia resmi','https://www.jiosaavn.com/'),link('Spotify','Buka penyedia resmi','https://open.spotify.com/'),const Divider(),
    Text('Scrobbling',style:Theme.of(context).textTheme.headlineSmall),const Text('ListenBrainz mencatat lagu Audius yang benar-benar didengarkan, bukan menyediakan stream. Token disimpan di memori selama sesi ini saja. Tidak ada token di backup.'),ListenableBuilder(listenable:widget.music.listenBrainz,builder:(context,_)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(widget.music.listenBrainz.status),if(widget.music.listenBrainz.connected)OutlinedButton(onPressed:widget.music.listenBrainz.disconnect,child:const Text('Putuskan ListenBrainz'))else ...[TextField(controller:token,obscureText:true,autocorrect:false,enableSuggestions:false,decoration:const InputDecoration(labelText:'Token ListenBrainz')),FilledButton(onPressed:busy?null:connect,child:const Text('Hubungkan'))]])),link('Akun ListenBrainz','Ambil token dari akun sendiri','https://listenbrainz.org/profile/'),link('Last.fm','Akun dan riwayat; belum ada autentikasi scrobble','https://www.last.fm/'),link('Libre.fm','Akun dan riwayat; belum ada autentikasi scrobble','https://libre.fm/'),const Divider(),
    Text('Backup library',style:Theme.of(context).textTheme.headlineSmall),const Text('Ekspor favorit, playlist, dan riwayat dalam JSON. Simpan di tempat pribadi. Pemulihan menggabungkan data, bukan menghapusnya.'),OutlinedButton.icon(onPressed:()async{await Clipboard.setData(ClipboardData(text:widget.music.exportBackup()));if(mounted)setState(()=>message='JSON disalin. Simpan di file atau catatan pribadi.');},icon:const Icon(Icons.copy),label:const Text('Salin backup JSON')),TextField(controller:backup,minLines:2,maxLines:5,decoration:const InputDecoration(labelText:'Tempel JSON backup',border:OutlineInputBorder())),FilledButton(onPressed:restore,child:const Text('Pulihkan & gabungkan')),if(message.isNotEmpty)Padding(padding:const EdgeInsets.symmetric(vertical:12),child:Text(message)),const SizedBox(height:12),const Text('Monochrome: referensi desain; tidak menggunakan endpoint streaming yang belum terotorisasi.') ]));
}
