import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:file_selector/file_selector.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:math' as math;
import 'listenbrainz.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _host = 'api.audius.co';
const _key = String.fromEnvironment('AUDIUS_API_KEY');
Uri audiusUri(String path, [Map<String, String> query = const {}]) =>
    Uri.https(_host, '/v1/$path', {'app_name': 'SWANSIC', ...query});

class Track {
  const Track({required this.id, required this.title, required this.artist,
    required this.art, required this.seconds, required this.genre,
    this.provider = 'Audius', this.media = '', this.license = ''});
  final String id, title, artist, art, genre, provider, media, license;
  final int seconds;
  factory Track.fromJson(Map<String, dynamic> j) {
    final user = j['user'];
    final artwork = j['artwork'];
    return Track(id: '${j['id'] ?? ''}', title: '${j['title'] ?? 'Untitled'}',
      artist: '${j['artist'] ?? (user is Map ? user['name'] : null) ?? 'Unknown artist'}',
      art: '${j['art'] ?? (artwork is Map ? artwork['480x480'] ?? artwork['150x150'] ?? artwork['1000x1000'] : null) ?? ''}',
      seconds: (num.tryParse('${j['duration'] ?? 0}') ?? 0).round(), genre: '${j['genre'] ?? ''}', provider: '${j['provider'] ?? 'Audius'}', media: '${j['media'] ?? ''}', license: '${j['license'] ?? ''}');
  }
  Map<String,dynamic> toJson() => {'id':id,'title':title,'artist':artist,'art':art,'duration':seconds,'genre':genre,'provider':provider,'media':media,'license':license};
  Uri? get licenseUri {
    final u=Uri.tryParse(license);
    return u!=null && ['http','https'].contains(u.scheme) && (u.host=='creativecommons.org'||u.host=='www.creativecommons.org') ? u.replace(scheme:'https') : null;
  }
  Uri get audioUri {
    if (provider == 'Audius') return audiusUri('tracks/${Uri.encodeComponent(id)}/stream');
    if (provider == 'Local' && media.isNotEmpty && RegExp(r'^local-[a-f0-9]{64}$').hasMatch(id)) return Uri.file(media);
    final uri = Uri.tryParse(media);
    if (provider == 'Jamendo' && RegExp(r'^jamendo-\d+$').hasMatch(id) && uri != null && uri.scheme == 'https' &&
        (uri.host == 'jamendo.com' || uri.host.endsWith('.jamendo.com'))) return uri;
    throw const FormatException('Sumber audio tidak didukung');
  }
  AudioSource get source => AudioSource.uri(audioUri,
    tag: MediaItem(id: id, title: title, artist: artist, duration: seconds > 0 ? Duration(seconds:seconds) : null,
      artUri: art.startsWith('https://') ? Uri.tryParse(art) : null));
}

class Music extends ChangeNotifier {
  final player = AudioPlayer();
  final listenBrainz=ListenBrainz();
  Timer? _listenTimer;
  String? _listenId;
  int _listenMs=0,_lastPosition=0,_startedAt=0;
  bool _submitted=false;
  void _sampleListen(){
    final t=current;
    if(t==null||t.provider=='Local'||changing||!listenBrainz.connected){_listenId=null;_listenMs=0;return;}
    final pos=player.position.inMilliseconds;
    if(_listenId!=t.id||(_lastPosition>5000&&pos<1000)){
      _listenId=t.id;_listenMs=0;_submitted=false;_lastPosition=pos;_startedAt=DateTime.now().millisecondsSinceEpoch~/1000;return;
    }
    final delta=pos-_lastPosition;_lastPosition=pos;
    if(!player.playing||player.processingState!=ProcessingState.ready)return;
    if(delta>0&&delta<=2500)_listenMs+=delta;
    final duration=player.duration?.inMilliseconds??t.seconds*1000;
    if(!_submitted&&duration>30000&&_listenMs>=math.min(duration~/2,240000)){
      _submitted=true;unawaited(listenBrainz.submit(t.title,t.artist,_startedAt));
    }
  }
  // Local audio and device-specific paths never leave the device in a backup.
  List<Track> _portable(List<Track> ts) => ts.where((t) => t.provider != 'Local').toList();
  String exportBackup()=>jsonEncode({'format':'swansic-library-v1','favorites':_portable(favorites),'history':_portable(history),'playlists':{for(final e in playlists.entries)e.key:_portable(e.value)}});
  Future<void> restoreBackup(String raw) async {
    if(raw.length>4000000)throw const FormatException('Backup terlalu besar');
    final data=jsonDecode(raw);
    if(data is! Map||data['format']!='swansic-library-v1'||data['playlists'] is! Map)throw const FormatException('Format backup SWANSIC tidak valid');
    List<Track> decode(dynamic value){if(value is! List||value.length>10000)throw const FormatException('Daftar lagu tidak valid');return value.map((e){if(e is! Map||e['id'] is! String||e['title'] is! String||e['artist'] is! String||!RegExp(r'^[A-Za-z0-9_-]{1,100}$').hasMatch(e['id']))throw const FormatException('Data lagu tidak valid');final t=Track.fromJson(Map<String,dynamic>.from(e)); if(t.provider=='Local')throw const FormatException('File lokal harus diimpor kembali'); t.audioUri; return t;}).toList();}
    final fav=decode(data['favorites']);final hist=decode(data['history']);final restored=<String,List<Track>>{};
    final lists=data['playlists'] as Map;if(lists.length>1000)throw const FormatException('Playlist terlalu banyak');
    for(final entry in lists.entries){if(entry.key is! String||(entry.key as String).trim().isEmpty)throw const FormatException('Nama playlist tidak valid');restored[entry.key as String]=decode(entry.value);}
    // Merge rather than replacing existing entries.
    final f=_merge(favorites,fav);final h=_merge(history,hist).take(50).toList();final p=<String,List<Track>>{...playlists};
    for(final e in restored.entries){p[e.key]=_merge(p[e.key]??[],e.value);}
    await _prefs.setString('favorites',jsonEncode(f));await _prefs.setString('history',jsonEncode(h));await _prefs.setString('playlists',jsonEncode(p));
    favorites=f;history=h;playlists..clear()..addAll(p);refresh();
  }
  final _prefs = SharedPreferencesAsync();
  List<Track> localTracks = [];
  String jamendoId = '';
  String youtubeKey = '';
  bool importing = false;
  Future<void> configureSources(String jamendo, String youtube) async {
    jamendoId = jamendo.trim(); youtubeKey = youtube.trim();
    await _prefs.setString('jamendoClientId',jamendoId);
    await _prefs.setString('youtubeApiKey',youtubeKey);
    refresh();
  }
  Future<int> importLocal() async {
    if(importing) return 0;
    importing=true; refresh();
    var count=0;
    try {
      final selected=await openFiles(acceptedTypeGroups: [const XTypeGroup(label: 'Audio', extensions: ['mp3','flac','m4a','aac','wav','ogg','opus'])]);
      if(selected.isEmpty)return 0;
      final dir=Directory('${(await getApplicationSupportDirectory()).path}/swansic-audio');
      await dir.create(recursive:true);
      for(final f in selected){
        final path=f.path;
        
        final file=File(path);
        final ext=f.name.split('.').last.toLowerCase();
        if(!['mp3','flac','m4a','aac','wav','ogg','opus'].contains(ext))continue;
        final digest=await sha256.bind(file.openRead()).first;
        final id='local-$digest';
        if(localTracks.any((t)=>t.id==id))continue;
        final dest=File('${dir.path}/$digest.$ext');
        final partial=File('${dest.path}.part');
        try{await file.copy(partial.path);await partial.rename(dest.path);}catch(_){if(await partial.exists())await partial.delete();rethrow;}
        localTracks.add(Track(id:id,title:f.name.replaceFirst(RegExp(r'\.[^.]+$'),''),artist:'Musik pribadi',art:'',seconds:0,genre:'',provider:'Local',media:dest.path));
        await _prefs.setString('localTracks',jsonEncode(localTracks));count++;
      }
      return count;
    }finally{importing=false;refresh();}
  }
  Future<List<Track>> searchJamendo(String q,{int offset=0}) async {
    if(jamendoId.isEmpty)return [];
    final r=await _client.get(Uri.https('api.jamendo.com','/v3.0/tracks/',{'client_id':jamendoId,'format':'json','limit':'50','offset':'$offset','search':q,'audioformat':'mp32'})).timeout(const Duration(seconds:18));
    if(r.statusCode!=200)throw Exception('Jamendo HTTP ${r.statusCode}');
    final json=jsonDecode(r.body) as Map;
    if(json['headers'] is! Map || json['headers']['status']!='success')throw const FormatException('Periksa Jamendo Client ID');
    final tracks=<Track>[];
    for(final j in (json['results'] as List? ?? [])){
      if(j is! Map)continue;
      final id='${j['id']??''}', license='${j['license_ccurl']??''}';
      if(!RegExp(r'^\d+$').hasMatch(id)||license.isEmpty)continue;
      final t=Track(id:'jamendo-$id',title:'${j['name']??''}',artist:'${j['artist_name']??''}',art:'${j['image']??''}',seconds:(num.tryParse('${j['duration']??0}')??0).round(),genre:'',provider:'Jamendo',media:'${j['audio']??''}',license:license);
      try{t.audioUri;if(t.licenseUri!=null)tracks.add(t);}catch(_){}
    }
    return tracks;
  }

  final _client = http.Client();
  final _subscriptions = <StreamSubscription<dynamic>>[];
  Timer? _sleepTimer;
  DateTime? sleepUntil;
  void setSleep(int minutes){
    _sleepTimer?.cancel();sleepUntil=null;
    if(minutes>0){sleepUntil=DateTime.now().add(Duration(minutes:minutes));_sleepTimer=Timer(Duration(minutes:minutes),() async {sleepUntil=null;try{await player.pause();}catch(_){}refresh();});}
    refresh();
  }
  List<Track> trending = [], results = [], favorites = [], history = [], queue = [];
  final playlists = <String,List<Track>>{};
  bool loading = false, searching = false, changing = false;
  bool moreTrending = true, moreResults = true;
  int _trendingOffset = 0, _resultOffset = 0;
  String _query = '';
  static const pageSize = 50;
  int _trendingGeneration = 0;
  String trendingPeriod = 'week';
  String? error, searchError, playbackError;
  int _searchGeneration = 0;
  bool _disposed = false;
  Track? get current {
    final i = player.currentIndex;
    return i != null && i >= 0 && i < queue.length ? queue[i] : null;
  }
  bool liked(Track t) => favorites.any((f) => f.id == t.id);
  void refresh() { if (!_disposed) notifyListeners(); }
  Future<void> init() async {
    _listenTimer=Timer.periodic(const Duration(seconds:1),(_)=>_sampleListen());
    _subscriptions.add(player.playerStateStream.listen((_) => refresh()));
    _subscriptions.add(player.currentIndexStream.listen((_) {
      final t = current;
      if (t != null && !changing) _remember(t);
      refresh();
    }));
    _subscriptions.add(player.shuffleModeEnabledStream.listen((_) => refresh()));
    _subscriptions.add(player.loopModeStream.listen((_) => refresh()));
    _subscriptions.add(player.errorStream.listen((e) { playbackError = 'Audio tidak tersedia: ${e.message ?? e.code}'; refresh(); }));
    try {
      List<Track> decode(String? data) => data == null ? [] : (jsonDecode(data) as List).map((e) => Track.fromJson(Map<String,dynamic>.from(e as Map))).toList();
      localTracks=decode(await _prefs.getString('localTracks'));
      jamendoId=await _prefs.getString('jamendoClientId')??'';
      youtubeKey=await _prefs.getString('youtubeApiKey')??'';
      favorites = decode(await _prefs.getString('favorites'));
      history = decode(await _prefs.getString('history'));
      final saved = await _prefs.getString('playlists');
      if(saved != null) {
        (jsonDecode(saved) as Map).forEach((k,v) => playlists[k.toString()] = (v as List).map((e) => Track.fromJson(Map<String,dynamic>.from(e as Map))).toList());
      }
    } catch (_) { /* Corrupt or unavailable local data does not block discovery. */ }
    refresh();
    await loadTrending();
  }
  Future<List<Track>> _fetch(String path, Map<String,String> query) async {
    final res = await _client.get(audiusUri(path,query), headers: {'Accept':'application/json', if(_key.isNotEmpty) 'x-api-key':_key}).timeout(const Duration(seconds:18));
    if(res.statusCode != 200) throw Exception('Audius HTTP ${res.statusCode}');
    final body = jsonDecode(res.body);
    final data = body['data'];
    if(data is! List) throw const FormatException('Respons katalog tidak valid');
    return data.whereType<Map>().where((j) => j['id'] != null && j['is_streamable'] != false && j['is_gated'] != true && j['is_stream_gated'] != true && j['is_unlisted'] != true && (j['stream_conditions'] == null || (j['stream_conditions'] is Map && (j['stream_conditions'] as Map).isEmpty))).map((j) => Track.fromJson(Map<String,dynamic>.from(j))).where((t) => t.id.isNotEmpty).toList();
  }
  List<Track> _merge(List<Track> old, List<Track> page) => <String,Track>{for(final t in old)t.id:t,for(final t in page)t.id:t}.values.toList();
  Future<void> loadTrending({bool append=false, String? period}) async {
    if(loading && period==null) return;
    if(append && !moreTrending)return;
    final gen=++_trendingGeneration;
    if(period!=null)trendingPeriod=period;
    if(!append){_trendingOffset=0;moreTrending=true;}
    loading=true;error=null;refresh();
    try {
      final page=await _fetch('tracks/trending',{'limit':'$pageSize','offset':'$_trendingOffset','time':trendingPeriod});
      if(gen!=_trendingGeneration)return;
      final next=_merge(append?trending:[],page);
      moreTrending=page.isNotEmpty&&(!append||next.length>trending.length)&&_trendingOffset+pageSize<100;
      trending=next;_trendingOffset+=pageSize;
    }catch(e){if(gen==_trendingGeneration)error='Katalog belum bisa dimuat. Coba lagi. ($e)';}
    finally{if(gen==_trendingGeneration){loading=false;refresh();}}
  }
  Future<void> search(String value,{bool append=false}) async {
    final q=value.trim();
    if(append&&(searching||!moreResults||q!=_query))return;
    final generation=++_searchGeneration;
    if(!append){results=[];_resultOffset=0;moreResults=true;_query=q;}
    searchError=null;searching=q.isNotEmpty;refresh();
    if(q.isEmpty)return;
    try{
      final messages=<String>[];
      Future<List<Track>> safe(Future<List<Track>> f,String source) async {try{return await f;}catch(_){messages.add('$source tidak dapat dimuat');return [];}}
      final pages=await Future.wait([safe(_fetch('tracks/search',{'query':q,'limit':'$pageSize','offset':'$_resultOffset'}),'Audius'),safe(searchJamendo(q,offset:_resultOffset),'Jamendo')]);
      final local=append?<Track>[]:localTracks.where((t)=>'${t.title} ${t.artist}'.toLowerCase().contains(q.toLowerCase())).toList();
      final found=[...local,...pages.expand((p)=>p)];
      if(generation==_searchGeneration){final next=_merge(append?results:[],found);moreResults=pages.any((p)=>p.length>=pageSize)&&(!append||next.length>results.length);results=next;_resultOffset+=pageSize;searchError=messages.isEmpty?null:messages.join(' Â· ');}
    }finally{if(generation==_searchGeneration){searching=false;refresh();}}
  }
  Future<void> play(Track t, List<Track> context) async {
    if(changing) return;
    changing = true; playbackError = null; refresh();
    try {
      if(current?.id == t.id && queue.length==context.length && listEquals(queue.map((e)=>e.id).toList(),context.map((e)=>e.id).toList())) { await player.seek(Duration.zero); }
      else {
        final unique = <String,Track>{for(final item in context) item.id:item, t.id:t};
        queue = unique.values.toList();
        final start = queue.indexWhere((e) => e.id == t.id);
        await player.setAudioSources(queue.map((e) => e.source).toList(), initialIndex:start, initialPosition:Duration.zero);
      }
      _remember(t);
      unawaited(_playSafe());
    } catch(e) { await player.stop(); queue = []; playbackError = 'Lagu ini tidak bisa diputar. Pilih lagu lain. ($e)'; }
    finally { changing = false; refresh(); }
  }
  Future<void> _playSafe() async { try { await player.play(); } catch(e) { playbackError = 'Pemutaran gagal: $e'; refresh(); } }
  Future<void> toggle() async {
    if(changing || current == null) return;
    try { if(player.playing && player.processingState != ProcessingState.completed) { await player.pause(); }
    else { if(player.processingState == ProcessingState.completed) await player.seek(Duration.zero); unawaited(_playSafe()); } }
    catch(e) { playbackError = 'Pemutaran gagal: $e'; refresh(); }
  }
  Future<void> next() async { if(!changing && player.hasNext) { try { await player.seekToNext(); } catch(e) { playbackError = '$e'; refresh(); } } }
  Future<void> previous() async { if(changing) return; try { if(player.position > const Duration(seconds:3) || !player.hasPrevious) { await player.seek(Duration.zero); } else { await player.seekToPrevious(); } } catch(e) { playbackError = '$e'; refresh(); } }
  Future<void> shuffle() async { if(changing || queue.isEmpty) return; if(!player.shuffleModeEnabled) await player.shuffle(); await player.setShuffleModeEnabled(!player.shuffleModeEnabled); }
  Future<void> repeat() async { await player.setLoopMode(switch(player.loopMode) {LoopMode.off => LoopMode.all, LoopMode.all => LoopMode.one, LoopMode.one => LoopMode.off}); }
  Future<void> _save(String key, Object value) async { try { await _prefs.setString(key,jsonEncode(value)); } catch (_) {} }
  void _remember(Track t) { history.removeWhere((e) => e.id == t.id); history.insert(0,t); if(history.length>50) history.removeLast(); unawaited(_save('history',history)); refresh(); }
  void favorite(Track t) { if(liked(t)) { favorites.removeWhere((e) => e.id == t.id); } else { favorites.insert(0,t); } unawaited(_save('favorites',favorites)); refresh(); }
  void createPlaylist(String name) { name = name.trim(); if(name.isEmpty || playlists.containsKey(name)) return; playlists[name]=[]; unawaited(_save('playlists',playlists)); refresh(); }
  void addToPlaylist(String name, Track t) { final list=playlists[name]; if(list==null || list.any((e)=>e.id==t.id)) return; list.add(t); unawaited(_save('playlists',playlists)); refresh(); }
  void removeFromPlaylist(String name,Track t) { playlists[name]?.removeWhere((e)=>e.id==t.id); unawaited(_save('playlists',playlists)); refresh(); }
  void deletePlaylist(String name) { playlists.remove(name); unawaited(_save('playlists',playlists)); refresh(); }
  @override void dispose() { _disposed=true; _sleepTimer?.cancel(); _listenTimer?.cancel(); listenBrainz.dispose(); for(final s in _subscriptions) { unawaited(s.cancel()); } _client.close(); unawaited(player.dispose()); super.dispose(); }
}
