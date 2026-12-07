import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'install_update.dart';

const defaultRepo = String.fromEnvironment('SWANSIC_UPDATE_REPO', defaultValue:'SwanWira088/swansic');
final _repoPattern = RegExp(r'^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$');
String? normalizeRepo(String raw) {
  var v = raw.trim().replaceFirst(RegExp(r'^https://github\.com/'), '').replaceFirst(RegExp(r'/$'), '');
  if (v.endsWith('.git')) v = v.substring(0,v.length-4);
  return _repoPattern.hasMatch(v) && v.split('/').every((p)=>p!='.' && p!='..') ? v : null;
}
List<int>? versionParts(String value) {
  final m = RegExp(r'^v?(\d+)\.(\d+)\.(\d+)$',caseSensitive:false).firstMatch(value.trim());
  return m == null ? null : [for(var i=1;i<=3;i++) int.parse(m.group(i)!)];
}
bool newerVersion(String remote,String local) {
  final a=versionParts(remote), b=versionParts(local);
  if(a==null||b==null)return false;
  for(var i=0;i<3;i++){if(a[i]!=b[i])return a[i]>b[i];}
  return false;
}
class AppRelease {
  const AppRelease(this.version,this.notes,this.download,this.page,{this.digest,this.size=0});
  final String? digest; final int size;
  final String version,notes; final Uri download,page;
}
Future<void> openExternal(BuildContext context,Uri uri) async {
  try { if(await launchUrl(uri,mode:LaunchMode.externalApplication))return; } catch(_){}
  if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Tautan tidak dapat dibuka.')));
}
class Updates extends ChangeNotifier {
  final _prefs=SharedPreferencesAsync();
  String repo='',version='—',status='Belum dikonfigurasi';
  AppRelease? release; bool busy=false,_disposed=false; DateTime? _lastCheck;
  void _notify(){if(!_disposed)notifyListeners();}
  Future<void> init() async {
    try {version=(await PackageInfo.fromPlatform()).version; repo=normalizeRepo(await _prefs.getString('updateRepo')??defaultRepo)??'';}
    catch(_){status='Konfigurasi belum bisa dibaca.';}
    _notify(); await check();
  }
  Future<void> configure(String value) async {
    final normalized=normalizeRepo(value); if(normalized==null)throw const FormatException('Masukkan owner/repo GitHub yang valid.');
    if(busy)return;
    await _prefs.setString('updateRepo',normalized);repo=normalized;release=null;_lastCheck=null;_notify();await check(force:true);
  }
  Future<void> check({bool force=false}) async {
    if(busy||_disposed)return;
    if(repo.isEmpty){status='Isi repository GitHub Releases di Pengaturan.';_notify();return;}
    if(!force&&_lastCheck!=null&&DateTime.now().difference(_lastCheck!)<const Duration(minutes:15))return;
    _lastCheck=DateTime.now();busy=true;status='Memeriksa pembaruan…';_notify();
    try {
      final response=await http.get(Uri.https('api.github.com','/repos/$repo/releases/latest'),headers:{'Accept':'application/vnd.github+json','User-Agent':'SWANSIC-Android'}).timeout(const Duration(seconds:15));
      if(response.statusCode!=200)throw Exception('GitHub HTTP ${response.statusCode}');
      final j=jsonDecode(response.body) as Map<String,dynamic>;
      final tag=j['tag_name']?.toString()??'';
      if(versionParts(tag)==null||versionParts(version)==null)throw const FormatException('Tag harus vX.Y.Z.');
      if(!newerVersion(tag,version)){release=null;status='Versi terbaru sudah terpasang.';return;}
      Uri? download; String? digest; int size=0;
      for(final a in (j['assets'] as List? ?? const [])){
        if(a is! Map)continue;
        final u=Uri.tryParse(a['browser_download_url']?.toString()??'');
        if(a['name']=='app-release.apk'&&u!=null&&u.scheme=='https'&&u.host=='github.com'&&u.path.toLowerCase().startsWith('/${repo.toLowerCase()}/releases/download/')&&u.path.endsWith('/app-release.apk')){download=u;digest=a['digest']?.toString();size=(a['size'] as num?)?.toInt()??0;break;}
      }
      if(download==null){release=null;status='Versi $tag ditemukan, tetapi app-release.apk belum tersedia.';return;}
      release=AppRelease(tag,j['body']?.toString()??'',download,Uri.https('github.com','/$repo/releases/tag/$tag'),digest:digest,size:size);status='Pembaruan $tag tersedia.';
    }catch(e){status='Gagal memeriksa update: $e';}
    finally{busy=false;_notify();}
  }
  @override void dispose(){_disposed=true;super.dispose();}
}
class UpdatePage extends StatefulWidget {
  const UpdatePage({super.key,required this.updates,this.onIntegrations});final Updates updates;final VoidCallback? onIntegrations;
  @override State<UpdatePage> createState()=>_UpdatePageState();
}
class _UpdatePageState extends State<UpdatePage>{
  late final input=TextEditingController(text:widget.updates.repo);String? invalid;
  @override void dispose(){input.dispose();super.dispose();}
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Pembaruan & pengaturan')),body:ListenableBuilder(listenable:widget.updates,builder:(context,_){final u=widget.updates;final r=u.release;return ListView(padding:const EdgeInsets.all(20),children:[Text('SWANSIC ${u.version}',style:Theme.of(context).textTheme.headlineSmall),const SizedBox(height:12),Text(u.status),const SizedBox(height:20),TextField(controller:input,autocorrect:false,decoration:InputDecoration(labelText:'Repository GitHub publik',hintText:'username/swansic',errorText:invalid,border:const OutlineInputBorder())),const SizedBox(height:8),const Text('Gunakan repository rilis milikmu yang tepercaya. Jangan memasukkan token atau password.'),const SizedBox(height:12),FilledButton(onPressed:u.busy?null:()async{try{await u.configure(input.text);if(mounted)setState(()=>invalid=null);}catch(e){if(mounted)setState(()=>invalid='Gunakan format owner/repo');}},child:const Text('Simpan & periksa')),OutlinedButton(onPressed:u.busy?null:()=>u.check(force:true),child:const Text('Periksa sekarang')),if(u.busy)const LinearProgressIndicator(),if(r!=null)...[const SizedBox(height:24),Text('Versi ${r.version}',style:Theme.of(context).textTheme.titleLarge),const SizedBox(height:8),Text(r.notes.isEmpty?'Tidak ada catatan rilis.':r.notes),const SizedBox(height:12),FilledButton.icon(onPressed:()=>showInstallUpdate(context,r),icon:const Icon(Icons.download),label:const Text('Unduh & instal dalam SWANSIC')),TextButton(onPressed:()=>openExternal(context,r.page),child:const Text('Lihat halaman rilis'))],const SizedBox(height:24),if(widget.onIntegrations!=null)OutlinedButton.icon(onPressed:widget.onIntegrations,icon:const Icon(Icons.hub_outlined),label:const Text('Integrasi musik & backup')),const SizedBox(height:12),const Text('Pemeriksaan otomatis saat aplikasi dibuka atau kembali aktif. Unduhan dilakukan di SWANSIC, konfirmasi instalasi melalui Android. Tidak memeriksa saat aplikasi ditutup. Sumber musik: Audius, Jamendo, file pribadi dan video resmi YouTube.')]);}));
}
