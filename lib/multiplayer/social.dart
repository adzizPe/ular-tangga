import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:uuid/uuid.dart';
import '../core/assets/art.dart';
import '../game/models/match_state.dart';
import 'session.dart';
import '../services/audio/sound.dart';

class Social extends ChangeNotifier {
  Social(this.online);
  final Online online;
  Timer? _poll, _beat, _toast;
  final _peers = <int, ({String id, RTCPeerConnection pc})>{};
  final _tracks = <int, MediaStreamTrack>{};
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
      if (call != _call) return;
      if (speaking) await _sync(data);
      if (call != _call) return;
      for (final e in (data['events'] as List).cast<Json>()) {
        if (gen != _epoch) return;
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
          if (!sdp.startsWith('v=0') ||
              sdp.length > 60000 ||
              RegExp(r'^m=(?!audio )', multiLine: true).hasMatch(sdp)) {
            continue;
          }
          await peer.pc.setRemoteDescription(
            RTCSessionDescription(sdp, d['type']),
          );
          if (d['type'] == 'offer' && speaking) {
            await _describe(e['seat'], false);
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
      message = 'Suara aktif. Tunggu teman menyalakan mikrofon.';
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
      notifyListeners();
    } catch (_) {
      if (gen == _call) {
        message = 'Periksa izin mikrofon dan koneksi.';
        leave();
      }
    }
  }

  Future<void> _sync(Json data) async {
    final gen = _call;
    final voices = (data['voices'] as List).cast<Json>();
    final mine = online.room!.seat;
    for (final s in _peers.keys.toList()) {
      if (!voices.any((v) => v['seat'] == s && v['session'] == _peers[s]?.id)) {
        _remove(s);
      }
    }
    for (final remote in voices) {
      if (gen != _call) return;
      final seat = remote['seat'] as int;
      if (seat == mine) {
        if (remote['session'] != _session) leave();
        continue;
      }
      if (_peers.containsKey(seat)) continue;
      final pc = await createPeerConnection({
        'iceServers': data['rtc']['iceServers'],
        'sdpSemantics': 'unified-plan',
      });
      if (gen != _call) {
        await pc.close();
        await pc.dispose();
        return;
      }
      _peers[seat] = (id: remote['session'] as String, pc: pc);
      pc.onTrack = (e) {
        if (_peers[seat]?.pc == pc && e.track.kind == 'audio') {
          _tracks[seat] = e.track..enabled = !deafened;
          message = '';
          notifyListeners();
        }
      };
      pc.onConnectionState = (s) {
        if (_peers[seat]?.pc != pc) return;
        if (s == RTCPeerConnectionState.RTCPeerConnectionStateConnected) {
          message = 'Suara terhubung • ${_tracks.length} teman';
          _toast?.cancel();
          _toast = Timer(const Duration(seconds: 3), () {
            if (gen == _call && message.startsWith('Suara terhubung')) {
              message = '';
              notifyListeners();
            }
          });
          notifyListeners();
          if (defaultTargetPlatform == TargetPlatform.android) {
            unawaited(
              Helper.setSpeakerphoneOnButPreferBluetooth()
                  .then<void>((_) {})
                  .catchError((Object _) {}),
            );
          }
        }
        if (s == RTCPeerConnectionState.RTCPeerConnectionStateFailed &&
            _peers[seat]?.pc == pc) {
          _remove(seat);
          message = 'Suara terputus. Mencoba menyambung kembali…';
          notifyListeners();
          // Ganti id agar kedua sisi membuang deskripsi lama setelah berganti jaringan.
          _session = const Uuid().v4();
          for (final other in _peers.keys.toList()) {
            _remove(other);
          }
          _voice(true, join: true)
              .then((_) {
                if (gen == _call) _wake();
              })
              .catchError((Object _) {});
        }
      };
      for (final track in _stream!.getAudioTracks()) {
        await pc.addTrack(track, _stream!);
      }
      if (gen == _call && mine < seat) unawaited(_describe(seat, true));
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
        offer ? await pc.createOffer() : await pc.createAnswer(),
      );
      await complete.future.timeout(
        const Duration(seconds: 5),
        onTimeout: () {},
      );
      if (_peers[seat] != peer) return;
      final local = await pc.getLocalDescription();
      if (_peers[seat] != peer || local == null) return;
      await online.send({
        'kind': 'signal',
        'session': _session,
        'to': seat,
        'toSession': peer.id,
        'description': {'type': local.type, 'sdp': local.sdp},
      });
    } catch (_) {
      if (_peers[seat] == peer) _remove(seat);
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
    if (pc != null) {
      pc.close().then((_) => pc.dispose()).catchError((Object _) {});
    }
  }

  Future<void> _release(MediaStream stream) async {
    for (final track in stream.getTracks()) {
      track.onEnded = null;
      await track.stop();
    }
    await stream.dispose();
  }

  void leave() {
    _call++;
    _beat?.cancel();
    _toast?.cancel();
    if (message.startsWith('Suara aktif') ||
        message.startsWith('Suara terhubung')) {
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
