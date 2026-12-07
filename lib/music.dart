import 'dart:async';
import 'dart:convert';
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
    required this.art, required this.seconds, required this.genre});
  final String id, title, artist, art, genre;
  final int seconds;
  factory Track.fromJson(Map<String, dynamic> j) {
    final user = j['user'];
    final artwork = j['artwork'];
    return Track(id: '${j['id'] ?? ''}', title: '${j['title'] ?? 'Untitled'}',
      artist: '${j['artist'] ?? (user is Map ? user['name'] : null) ?? 'Unknown artist'}',
      art: '${j['art'] ?? (artwork is Map ? artwork['480x480'] ?? artwork['150x150'] ?? artwork['1000x1000'] : null) ?? ''}',
      seconds: (num.tryParse('${j['duration'] ?? 0}') ?? 0).round(), genre: '${j['genre'] ?? ''}');
  }
  Map<String,dynamic> toJson() => {'id':id,'title':title,'artist':artist,'art':art,'duration':seconds,'genre':genre};
  AudioSource get source => AudioSource.uri(audiusUri('tracks/${Uri.encodeComponent(id)}/stream'),
    tag: MediaItem(id: id, title: title, artist: artist, duration: seconds > 0 ? Duration(seconds:seconds) : null,
      artUri: art.startsWith('https://') ? Uri.tryParse(art) : null));
}

class Music extends ChangeNotifier {
  final player = AudioPlayer();
  final _prefs = SharedPreferencesAsync();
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
      final found=await _fetch('tracks/search',{'query':q,'limit':'$pageSize','offset':'$_resultOffset'});
      if(generation==_searchGeneration){final next=_merge(append?results:[],found);moreResults=found.isNotEmpty&&(!append||next.length>results.length);results=next;_resultOffset+=pageSize;}
    }catch(e){if(generation==_searchGeneration)searchError='Pencarian gagal. Coba kembali. ($e)';}
    finally{if(generation==_searchGeneration){searching=false;refresh();}}
  }
  Future<void> play(Track t, List<Track> context) async {
    if(changing) return;
    changing = true; playbackError = null; refresh();
    try {
      if(current?.id == t.id) { await player.seek(Duration.zero); }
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
  @override void dispose() { _disposed=true; _sleepTimer?.cancel(); for(final s in _subscriptions) { unawaited(s.cancel()); } _client.close(); unawaited(player.dispose()); super.dispose(); }
}
