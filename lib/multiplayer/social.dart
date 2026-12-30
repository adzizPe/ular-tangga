import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:uuid/uuid.dart';
import '../core/assets/art.dart';
import '../game/models/match_state.dart';
import 'session.dart';
import '../services/audio/sound.dart';

// Default flutter_webrtc juga meminta video. Server hanya menerima satu media audio.
const _audioOnly = <String, dynamic>{
  'mandatory': {'OfferToReceiveAudio': true, 'OfferToReceiveVideo': false},
  'optional': <dynamic>[],
};

bool isVoiceSdp(String sdp) =>
    sdp.startsWith('v=0') &&
    sdp.length < 60000 &&
    RegExp(r'^m=audio ', multiLine: true).hasMatch(sdp) &&
    !RegExp(r'^m=(?!audio )', multiLine: true).hasMatch(sdp);

class Social extends ChangeNotifier {
  Social(this.online);
  final Online online;
  Timer? _poll, _beat, _toast, _rejoin;
  final _peers = <int, ({String id, RTCPeerConnection pc})>{};
  final _tracks = <int, MediaStreamTrack>{};
  final _timeouts = <int, Timer>{};
  final _connected = <int>{};
  MediaStream? _stream;
  String _session = '', message = '';
  int _cursor = 0, _epoch = 0, _call = 0;
  bool _active = false,
      _sending = false,
      muted = false,
      deafened = false,
      joining = false;
  bool get speaking => _stream != null && !joining;
  void Function(int seat, String emote)? react;
  int _lastEmote = 0;
  void _receiveEmote(int seat, String key, int id) {
    if (!_active ||
        id <= _lastEmote ||
        seat == online.room?.seat ||
        !emotes.contains(key)) {
      return;
    }
    _lastEmote = id;
    react?.call(seat, key);
  }

  int? _reading;
  bool _again = false;
  void _wake() {
    if (!_active || !speaking) return;
    _poll?.cancel();
    if (_reading == _epoch) {
      _again = true;
      return;
    }
    unawaited(_read(_epoch));
  }

  void start() {
    if (_active || online.room == null || online.room?.status == 'closed') {
      return;
    }
    _active = true;
    online.voiceUpdate = _wake;
    online.onEmote = _receiveEmote;
    _read(_epoch);
  }

  void stop() {
    _active = false;
    online.voiceUpdate = null;
    _again = false;
    online.onEmote = null;
    _lastEmote = 0;
    _epoch++;
    _poll?.cancel();
    _cursor = 0;
    leave();
  }

  Future<void> emote(String key) async {
    if (!_active || _sending || !emotes.contains(key)) return;
    _sending = true;
    final gen = _epoch;
    try {
      await online.send({'kind': 'emote', 'emote': key});
      if (gen == _epoch) react?.call(online.room!.seat, key);
    } catch (_) {
      if (gen == _epoch) {
        message = 'Emote belum terkirim.';
        notifyListeners();
      }
    } finally {
      _sending = false;
    }
  }

  Future<void> _read(int gen) async {
    _reading = gen;
    final call = _call;
    try {
      final data = await online.social(_cursor);
      if (gen != _epoch) return;
      // Jangan menghabiskan antrean tawaran saat izin/join masih diproses.
      if (call != _call || joining || _rejoin != null) return;
      if (speaking && !await _sync(data)) return;
      if (call != _call) return;
      for (final e in (data['events'] as List).cast<Json>()) {
        if (gen != _epoch || call != _call) return;
        if (e['id'] <= _cursor) continue;
        _cursor = e['id'];
        if (e['kind'] == 'emote' &&
            e['seat'] != online.room?.seat &&
            data['serverTime'] - e['at'] < 3500 &&
            emotes.contains(e['emote'])) {
          _receiveEmote(e['seat'], e['emote'], e['id']);
        }
        if (e['kind'] == 'signal' && speaking && e['toSession'] == _session) {
          final peer = _peers[e['seat']];
          if (peer == null || peer.id != e['session']) continue;
          final d = e['description'];
          final sdp = d['sdp'] as String;
          if (!isVoiceSdp(sdp)) continue;
          final offer = d['type'] == 'offer';
          if (!offer && d['type'] != 'answer') continue;
          if (offer != ((e['seat'] as int) < online.room!.seat)) continue;
          try {
            await peer.pc.setRemoteDescription(
              RTCSessionDescription(sdp, d['type']),
            );
            if (offer && speaking && _peers[e['seat']] == peer) {
              // Satu relai yang lambat tidak boleh menahan jawaban ke peserta lain.
              unawaited(_describe(e['seat'], false));
            }
          } catch (_) {
            if (_peers[e['seat']] == peer) _retry(e['seat']);
          }
        }
      }
    } catch (_) {
      if (gen == _epoch && speaking) {
        message = 'Suara belum tersambung.';
        notifyListeners();
      }
    } finally {
      if (gen == _epoch && _active) {
        _reading = null;
        final delay = _again
            ? Duration.zero
            : Duration(seconds: online.live && !speaking ? 3 : 1);
        _again = false;
        _poll = Timer(delay, () => _read(gen));
      }
    }
  }

  Future<void> _voice(bool enabled, {bool join = false, String? id}) async {
    await online.send({
      'kind': 'voice',
      'session': id ?? _session,
      'enabled': enabled,
      'muted': muted,
      'join': join,
    });
  }

  void _showVoiceStatus(String text) {
    _toast?.cancel();
    message = text;
    _toast = Timer(const Duration(seconds: 4), () {
      if (message == text) {
        message = '';
        notifyListeners();
      }
    });
    notifyListeners();
  }

  Future<void> join() async {
    if (online.room?.public != false ||
        !_active ||
        joining ||
        speaking ||
        !online.connected) {
      return;
    }
    joining = true;
    message = '';
    notifyListeners();
    final gen = ++_call;
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final allowed = await Sound.channel.invokeMethod<bool>('requestMic');
        if (gen != _call) return;
        if (allowed != true) {
          message =
              'Izinkan mikrofon di Pengaturan Android → Aplikasi → Ular Tangga → Izin.';
          leave();
          return;
        }
        // GameAudio tetap memegang fokus bersama untuk musik, efek dan WebRTC.
        await Helper.setAndroidAudioConfiguration(
          AndroidAudioConfiguration(
            manageAudioFocus: false,
            androidAudioMode: AndroidAudioMode.inCommunication,
            androidAudioStreamType: AndroidAudioStreamType.voiceCall,
            androidAudioAttributesUsageType:
                AndroidAudioAttributesUsageType.voiceCommunication,
            androidAudioAttributesContentType:
                AndroidAudioAttributesContentType.speech,
          ),
        );
        if (gen != _call) return;
      }
      final stream = await navigator.mediaDevices.getUserMedia({
        'video': false,
        'audio': {
          'echoCancellation': true,
          'noiseSuppression': true,
          'autoGainControl': true,
        },
      });
      if (gen != _call) {
        await _release(stream);
        return;
      }
      _stream = stream;
      if (stream.getAudioTracks().isEmpty) {
        throw StateError('Mikrofon tidak tersedia');
      }
      if (defaultTargetPlatform == TargetPlatform.android) {
        try {
          await Helper.setSpeakerphoneOnButPreferBluetooth();
        } catch (_) {
          /* Gunakan rute audio sistem. */
        }
        if (gen != _call) return;
      }
      for (final track in stream.getAudioTracks()) {
        track.onEnded = () {
          if (gen == _call) leave();
        };
      }
      final id = _session = const Uuid().v4();
      await _voice(true, join: true);
      if (gen != _call) {
        if (_active) await _voice(false, id: id);
        return;
      }
      joining = false;
      _showVoiceStatus('Minta teman mengetuk ikon mikrofon untuk bergabung.');
      _wake();
      int missed = 0;
      _beat = Timer.periodic(const Duration(seconds: 5), (_) async {
        try {
          await _voice(true, join: missed > 0);
          missed = 0;
        } catch (_) {
          if (gen == _call && ++missed >= 2) {
            message = 'Sesi suara berakhir.';
            leave();
          }
        }
      });
    } catch (_) {
      if (gen == _call) {
        message = 'Periksa izin mikrofon dan koneksi.';
        leave();
      }
    }
  }

  Future<bool> _sync(Json data) async {
    final gen = _call;
    final voices = (data['voices'] as List).cast<Json>();
    final mine = online.room!.seat;
    if (!voices.any((v) => v['seat'] == mine && v['session'] == _session)) {
      // Poll yang berjalan bersamaan dengan join bisa berisi snapshot lama.
      return false;
    }
    for (final s in _peers.keys.toList()) {
      if (!voices.any((v) => v['seat'] == s && v['session'] == _peers[s]?.id)) {
        _remove(s);
        if (_peers.isEmpty) {
          _showVoiceStatus('Suara aktif. Tunggu teman bergabung.');
        }
      }
    }
    for (final remote in voices) {
      if (gen != _call) return false;
      final seat = remote['seat'] as int;
      if (seat == mine) continue;
      if (_peers.containsKey(seat)) continue;
      final pc = await createPeerConnection({
        'iceServers': data['rtc']['iceServers'],
        'sdpSemantics': 'unified-plan',
      });
      if (gen != _call) {
        await pc.close();
        await pc.dispose();
        return false;
      }
      _peers[seat] = (id: remote['session'] as String, pc: pc);
      _timeouts[seat] = Timer(const Duration(seconds: 20), () {
        if (_peers[seat]?.pc == pc && !_connected.contains(seat)) _retry(seat);
      });
      pc.onTrack = (e) {
        if (_peers[seat]?.pc == pc && e.track.kind == 'audio') {
          _tracks[seat] = e.track..enabled = !deafened;
          notifyListeners();
        }
      };
      pc.onConnectionState = (s) {
        if (_peers[seat]?.pc != pc) return;
        if (s == RTCPeerConnectionState.RTCPeerConnectionStateConnected) {
          _timeouts.remove(seat)?.cancel();
          _connected.add(seat);
          _showVoiceStatus('Suara terhubung • ${_connected.length} teman');
          if (defaultTargetPlatform == TargetPlatform.android) {
            unawaited(
              Helper.setSpeakerphoneOnButPreferBluetooth()
                  .then<void>((_) {})
                  .catchError((Object _) {}),
            );
          }
        }
        if (s == RTCPeerConnectionState.RTCPeerConnectionStateFailed) {
          _retry(seat);
        } else if (s ==
            RTCPeerConnectionState.RTCPeerConnectionStateDisconnected) {
          _connected.remove(seat);
          _timeouts[seat] ??= Timer(const Duration(seconds: 8), () {
            if (_peers[seat]?.pc == pc) _retry(seat);
          });
        }
      };
      try {
        final stream = _stream!;
        for (final track in stream.getAudioTracks()) {
          await pc.addTrack(track, stream);
        }
        if (gen == _call && mine < seat) unawaited(_describe(seat, true));
      } catch (_) {
        if (_peers[seat]?.pc == pc) _retry(seat);
      }
    }
    return true;
  }

  void _retry(int seat) {
    if (!_peers.containsKey(seat)) return;
    _remove(seat);
    message = 'Suara terputus. Mencoba menyambung kembali…';
    notifyListeners();
    // Kursi kecil mengajukan tawaran baru pada sinkronisasi berikutnya.
    // Jika kita penerima terakhir, minta mereka mengulang tawaran dengan ID baru.
    if (speaking && _peers.isEmpty && online.room!.seat > seat) {
      final gen = _call;
      _rejoin ??= Timer(const Duration(seconds: 2), () async {
        if (gen != _call) return;
        _session = const Uuid().v4();
        try {
          await _voice(true, join: true);
        } catch (_) {
          // Heartbeat akan mendaftarkan ulang sesi setelah koneksi pulih.
        } finally {
          if (gen == _call) {
            _rejoin = null;
            _wake();
          }
        }
      });
    }
  }

  Future<void> _describe(int seat, bool offer) async {
    final peer = _peers[seat];
    if (peer == null) return;
    final pc = peer.pc;
    final complete = Completer<void>();
    pc.onIceGatheringState = (state) {
      if (state == RTCIceGatheringState.RTCIceGatheringStateComplete &&
          !complete.isCompleted) {
        complete.complete();
      }
    };
    try {
      await pc.setLocalDescription(
        offer
            ? await pc.createOffer(_audioOnly)
            : await pc.createAnswer(_audioOnly),
      );
      await complete.future.timeout(
        const Duration(seconds: 6),
        onTimeout: () {},
      );
      if (_peers[seat] != peer) return;
      final local = await pc.getLocalDescription();
      if (_peers[seat] != peer) return;
      if (local == null || !isVoiceSdp(local.sdp ?? '')) {
        throw StateError('Deskripsi audio tidak valid');
      }
      await online.send({
        'kind': 'signal',
        'session': _session,
        'to': seat,
        'toSession': peer.id,
        'description': {'type': local.type, 'sdp': local.sdp},
      });
    } catch (_) {
      if (_peers[seat] == peer) _retry(seat);
    }
  }

  void toggleMic() {
    muted = !muted;
    for (final t in _stream?.getAudioTracks() ?? <MediaStreamTrack>[]) {
      t.enabled = !muted;
    }
    notifyListeners();
    _voice(true).catchError((Object _) {});
  }

  void toggleSpeaker() {
    deafened = !deafened;
    for (final t in _tracks.values) {
      t.enabled = !deafened;
    }
    notifyListeners();
  }

  void _remove(int seat) {
    final pc = _peers.remove(seat)?.pc;
    _tracks.remove(seat);
    _timeouts.remove(seat)?.cancel();
    _connected.remove(seat);
    if (pc != null) {
      pc.close().then((_) => pc.dispose()).catchError((Object _) {});
    }
  }

  Future<void> _release(MediaStream stream) async {
    for (final track in stream.getTracks()) {
      track.onEnded = null;
      try {
        await track.stop();
      } catch (_) {
        // Android mungkin sudah mencabut akses saat aplikasi dijeda.
      }
    }
    try {
      await stream.dispose();
    } catch (_) {
      // Mesin WebRTC bisa sudah dilepas oleh sistem.
    }
  }

  void leave() {
    _call++;
    _beat?.cancel();
    _rejoin?.cancel();
    _rejoin = null;
    _toast?.cancel();
    if (message.startsWith('Suara ') || message.startsWith('Minta teman')) {
      message = '';
    }
    for (final seat in _peers.keys.toList()) {
      _remove(seat);
    }
    if (_stream != null) unawaited(_release(_stream!));
    if (_session.isNotEmpty && online.saved) {
      _voice(false).catchError((Object _) {});
    }
    _session = '';
    _stream = null;
    muted = false;
    deafened = false;
    joining = false;
    notifyListeners();
  }

  @override
  void dispose() {
    stop();
    super.dispose();
  }
}
