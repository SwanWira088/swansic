import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'updates.dart';

const _channel = MethodChannel('com.swan.swansic/updater');
class InstallUpdatePage extends StatefulWidget {
  const InstallUpdatePage({super.key, required this.release});
  final AppRelease release;
  @override State<InstallUpdatePage> createState() => _InstallUpdatePageState();
}
class _InstallUpdatePageState extends State<InstallUpdatePage> {
  http.Client? client;
  bool busy=false, ready=false;
  double? progress;
  String status='Siap mengunduh APK dari GitHub Releases.';
  @override void dispose(){client?.close();super.dispose();}
  Future<void> download() async {
    if(busy)return;
    setState((){busy=true;ready=false;progress=0;status='Mengunduh…';});
    File? partial;
    IOSink? sink;
    final c=http.Client();client=c;
    try {
      final r=widget.release;
      if(r.digest==null || !RegExp(r'^sha256:[a-fA-F0-9]{64}$').hasMatch(r.digest!))throw const FormatException('Rilis tidak memiliki SHA-256 GitHub yang valid.');
      final path=await _channel.invokeMethod<String>('path');
      if(path==null)throw StateError('Folder pembaruan tidak tersedia');
      final file=File(path);partial=File('$path.part');
      if(await file.exists())await file.delete();
      if(await partial.exists())await partial.delete();
      final response=await c.send(http.Request('GET',r.download)).timeout(const Duration(seconds:30));
      if(response.statusCode!=200)throw HttpException('HTTP ${response.statusCode}');
      final expected=r.size;
      if(expected<=0||expected>300*1024*1024)throw const FormatException('Ukuran APK di luar batas');
      int received=0; sink=partial.openWrite();
      await for(final chunk in response.stream.timeout(const Duration(seconds:45))){
        received+=chunk.length;if(received>expected)throw const FormatException('Ukuran unduhan tidak sesuai');
        sink.add(chunk);
        if(mounted)setState(()=>progress=received/expected);
      }
      await sink.close();sink=null;
      if(received!=expected)throw const FormatException('Unduhan belum lengkap');
      if(mounted)setState(()=>status='Memverifikasi SHA-256…');
      final hash=await sha256.bind(partial.openRead()).first;
      if('sha256:$hash'!=r.digest!.toLowerCase())throw const FormatException('Checksum tidak cocok; APK ditolak');
      await partial.rename(path);partial=null;
      if(mounted)setState((){ready=true;status='APK terverifikasi. Tekan Instal pembaruan.';});
    }catch(e){if(mounted)setState(()=>status='Pembaruan gagal: $e');}
    finally{try{await sink?.close();if(partial!=null&&await partial.exists())await partial.delete();}catch(_){}c.close();if(mounted)setState(()=>busy=false);}
  }
  Future<void> install() async {
    try{final result=await _channel.invokeMethod<String>('install');if(mounted)setState(()=>status=result=='permission'?'Izinkan instalasi dari SWANSIC, kembali lalu tekan Instal lagi.':'Konfirmasi pembaruan pada dialog Android.');}catch(e){if(mounted)setState(()=>status='Tidak dapat memasang: $e');}
  }
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Software update')),body:ListView(padding:const EdgeInsets.all(20),children:[const Icon(Icons.system_update_rounded,size:72,color:Color(0xffd5b9ff)),const SizedBox(height:12),Text('SWANSIC ${widget.release.version}',textAlign:TextAlign.center,style:Theme.of(context).textTheme.headlineSmall),const SizedBox(height:12),Text(widget.release.notes),const SizedBox(height:16),Text(status),if(busy)...[const SizedBox(height:12),LinearProgressIndicator(value:progress),Text('${((progress??0)*100).round()}%')],const SizedBox(height:16),FilledButton.icon(onPressed:busy?null:ready?install:download,icon:Icon(ready?Icons.install_mobile:Icons.download),label:Text(ready?'Instal pembaruan':'Unduh pembaruan')),const SizedBox(height:12),const Text('Android akan memverifikasi tanda tangan APK. Data aplikasi tetap jika package dan signing key sama. Jangan hapus aplikasi lama jika instalasi gagal.') ]));
}
Future<void> showInstallUpdate(BuildContext context,AppRelease release) async { await Navigator.of(context).push<void>(MaterialPageRoute(builder:(_)=>InstallUpdatePage(release:release))); }
