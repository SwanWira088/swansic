import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Opt-in; token lives only in process memory and is never included in backups.
class ListenBrainz extends ChangeNotifier {
  String _token='';
  String status='Belum terhubung';
  bool get connected=>_token.isNotEmpty;
  bool _disposed=false;
  void _notify(){if(!_disposed)notifyListeners();}
  Future<void> connect(String value) async {
    final token=value.trim();if(token.isEmpty)return;
    final response=await http.get(Uri.https('api.listenbrainz.org','/1/validate-token'),headers:{'Authorization':'Token $token'}).timeout(const Duration(seconds:15));
    if(response.statusCode!=200 || jsonDecode(response.body)['valid']!=true)throw const FormatException('Token ListenBrainz tidak valid');
    if(_disposed)return;
    _token=token;status='Terhubung untuk sesi ini';_notify();
  }
  void disconnect(){_token='';status='Tidak terhubung';_notify();}
  Future<void> submit(String title,String artist,int startedAt) async {
    final token=_token;if(token.isEmpty)return;
    try {
      final r=await http.post(Uri.https('api.listenbrainz.org','/1/submit-listens'),headers:{'Authorization':'Token $token','Content-Type':'application/json'},body:jsonEncode({'listen_type':'single','payload':[{'listened_at':startedAt,'track_metadata':{'artist_name':artist,'track_name':title,'additional_info':{'submission_client':'SWANSIC','media_player':'SWANSIC'}}}]})).timeout(const Duration(seconds:15));
      if(_token==token){status=r.statusCode==200?'Listen tercatat: $title':'Gagal mencatat listen (HTTP ${r.statusCode})';_notify();}
    }catch(_){if(_token==token){status='Gagal mencatat listen. Periksa koneksi.';_notify();}}
  }
  @override void dispose(){_disposed=true;_token='';super.dispose();}
}
