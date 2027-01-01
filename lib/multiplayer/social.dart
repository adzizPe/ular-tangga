import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:uuid/uuid.dart';
import '../core/assets/art.dart';
import '../game/models/match_state.dart';
import 'session.dart';
import 'api.dart';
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

// Hanya satu m-line audio. Beberapa perangkat mengirim kandidat melalui
// onIceCandidate lebih dulu daripada pembaruan getLocalDescription().
String audioDescription(
  String sdp,
  Iterable<String> extra, {
  required bool relay,
}) {
  if (!isVoiceSdp(sdp)) throw const FormatException('SDP audio');
  final lines = const LineSplitter().convert(sdp);
  final candidates = <String>{
    ...lines.where((l) => l.startsWith('a=candidate:')),
    for (final c in extra)
      if (c.startsWith('candidate:') && !c.contains(RegExp(r'[\r\n]'))) 'a=$c',
  };
  if (relay) {
    candidates.removeWhere((c) => !c.contains(RegExp(r' typ relay(?: |$)')));
    if (candidates.isEmpty) throw const FormatException('Relai belum siap');
  }
  lines.removeWhere((l) => l.startsWith('a=candidate:'));
  final end = lines.indexOf('a=end-of-candidates');
  lines.insertAll(end < 0 ? lines.length : end, candidates);
  return '${lines.join("\r\n")}\r\n';
}

class Social extends ChangeNotifier {
  Social(this.online);
  final Online online;
  Timer? _poll, _beat, _rejoin;
  final _peers = <int, ({String id, RTCPeerConnection pc})>{};
  final _tracks = <int, MediaStreamTrack>{};
  final _timeouts = <int, Timer>{};
  final _connected = <int>{};
  final _media = <int>{};
  final _traffic = <int, ({int sent, int received, int stalled})>{};
  final _relay = <int>{};
  final _remoteMuted = <int>{};
  Timer? _monitor;
  bool get mediaReady => speaking && _media.isNotEmpty;
  String get status {
    if (muted) return 'Mikrofon dibisukan';
    if (deafened) return 'Speaker dimatikan';
    if (_peers.isEmpty) return 'Menunggu pemain ikut suara';
    if (!mediaReady) {
      return _connected.isEmpty
          ? 'Menyambungkan suara…'
          : 'Menunggu audio dua arah…';
    }
    if (_media.every(_remoteMuted.contains)) {
      return 'Mikrofon pemain lain dibisukan';
    }
    return 'Suara dua arah • ${_media.length} dari ${_peers.length} pemain';
  }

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

  Future<void> join() async {
    if (online.room?.status != 'playing' ||
        online.room?.kind == 'cup' ||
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
        final config = AndroidAudioConfiguration(
          manageAudioFocus: false,
          androidAudioMode: AndroidAudioMode.inCommunication,
          androidAudioStreamType: AndroidAudioStreamType.voiceCall,
          androidAudioAttributesUsageType:
              AndroidAudioAttributesUsageType.voiceCommunication,
          androidAudioAttributesContentType:
              AndroidAudioAttributesContentType.speech,
        );
        // Konfigurasikan sebelum inisialisasi modul AudioRecord dan AudioTrack.
        await WebRTC.initialize(
          options: {
            'androidAudioConfiguration': config.toMap(),
            'androidUseHardwareAudioProcessing': false,
          },
        );
        await Helper.setAndroidAudioConfiguration(config);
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
      notifyListeners();
      _monitor = Timer.periodic(const Duration(seconds: 2), (_) {
        for (final seat in _connected.toList()) {
          final peer = _peers[seat];
          if (peer != null) unawaited(_checkMedia(seat, peer.pc));
        }
      });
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
    } catch (error) {
      if (gen == _call) {
        message =
            online.room?.public == true &&
                error is ApiError &&
                (error.status == 403 || error.status == 503)
            ? 'Server belum mengaktifkan obrolan suara di Arena.'
            : 'Periksa izin mikrofon dan koneksi.';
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
    final mutedSeats = {
      for (final v in voices)
        if (v['muted'] == true) v['seat'] as int,
    };
    if (!setEquals(mutedSeats, _remoteMuted)) {
      _remoteMuted
        ..clear()
        ..addAll(mutedSeats);
      notifyListeners();
    }
    for (final s in _peers.keys.toList()) {
      if (!voices.any((v) => v['seat'] == s && v['session'] == _peers[s]?.id)) {
        _remove(s);
        notifyListeners();
      }
    }
    for (final remote in voices) {
      if (gen != _call) return false;
      final seat = remote['seat'] as int;
      if (seat == mine) continue;
      if (_peers.containsKey(seat)) continue;
      final servers = (data['rtc']['iceServers'] as List).cast<Json>();
      final turn = servers.any(
        (server) =>
            server['credential'] is String &&
            server['urls'].toString().contains(RegExp('turns?:')),
      );
      if (!turn && online.room!.public) {
        message = 'Relai suara Arena belum tersedia.';
        leave();
        return false;
      }
      // Relai menghindari jalur langsung yang buntu di jaringan seluler.
      final pc = await createPeerConnection({
        'iceServers': servers,
        'iceTransportPolicy': turn ? 'relay' : 'all',
        'sdpSemantics': 'unified-plan',
      });
      if (gen != _call) {
        await pc.close();
        await pc.dispose();
        return false;
      }
      if (turn) _relay.add(seat);
      _peers[seat] = (id: remote['session'] as String, pc: pc);
      message = '';
      notifyListeners();
      _timeouts[seat] = Timer(const Duration(seconds: 20), () {
        if (_peers[seat]?.pc == pc && !_connected.contains(seat)) _retry(seat);
      });
      void receive(MediaStreamTrack track) {
        if (_peers[seat]?.pc != pc || track.kind != 'audio') return;
        _tracks[seat] = track..enabled = !deafened;
        unawaited(Helper.setVolume(1.0, track).catchError((Object _) {}));
        notifyListeners();
      }

      pc.onTrack = (e) => receive(e.track);
      pc.onAddTrack = (_, track) => receive(track);
      pc.onAddStream = (stream) => stream.getAudioTracks().forEach(receive);
      pc.onConnectionState = (s) {
        if (_peers[seat]?.pc != pc) return;
        if (s == RTCPeerConnectionState.RTCPeerConnectionStateConnected) {
          _timeouts.remove(seat)?.cancel();
          _connected.add(seat);
          unawaited(_checkMedia(seat, pc));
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
          _media.remove(seat);
          notifyListeners();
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

  Future<void> _checkMedia(int seat, RTCPeerConnection pc) async {
    final old = _traffic[seat];
    try {
      final stats = await pc.getStats().timeout(
        const Duration(milliseconds: 1700),
      );
      if (_peers[seat]?.pc != pc || !_connected.contains(seat)) return;
      int packets(String type, String field) => stats
          .where(
            (r) =>
                r.type == type &&
                (r.values['kind'] ?? r.values['mediaType'] ?? 'audio') ==
                    'audio',
          )
          .fold<int>(
            0,
            (total, r) => total + ((r.values[field] as num?)?.toInt() ?? 0),
          );
      final sent = packets('outbound-rtp', 'packetsSent');
      final received = packets('inbound-rtp', 'packetsReceived');
      final flowing =
          sent > (old?.sent ?? 0) && received > (old?.received ?? 0);
      final stalled = flowing ? 0 : (old?.stalled ?? 0) + 1;
      _traffic[seat] = (sent: sent, received: received, stalled: stalled);
      if (flowing && _media.add(seat)) {
        message = '';
        notifyListeners();
      } else if (stalled >= 2 && _media.remove(seat)) {
        notifyListeners();
      }
      if (stalled >= 5 && !muted && !deafened && !_remoteMuted.contains(seat)) {
        _retry(seat);
      }
    } catch (_) {
      // Kegagalan membaca statistik tidak boleh memutus audio aktif.
      if (_peers[seat]?.pc == pc && _media.remove(seat)) notifyListeners();
    }
  }

  void _retry(int seat) {
    if (!_peers.containsKey(seat)) return;
    _remove(seat);
    message = 'Suara terputus. Mencoba menyambung kembali…';
    notifyListeners();
    // Kursi kecil mengajukan tawaran baru pada sinkronisasi berikutnya.
    // Penerima memerlukan sesi baru agar pengirim menawarkan ulang, juga pada tim.
    if (speaking && online.room!.seat > seat) {
      final gen = _call;
      _rejoin ??= Timer(const Duration(seconds: 2), () async {
        if (gen != _call) return;
        for (final other in _peers.keys.toList()) {
          _remove(other);
        }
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
    final candidates = <String>{};
    final relay = _relay.contains(seat);
    pc.onIceCandidate = (e) {
      if (e.candidate != null) candidates.add(e.candidate!);
      if (relay &&
          e.candidate?.contains(' typ relay') == true &&
          !complete.isCompleted) {
        // Satu kandidat TURN sudah cukup untuk memulai negosiasi audio.
        complete.complete();
      }
    };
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
        'description': {
          'type': local.type,
          'sdp': audioDescription(local.sdp!, candidates, relay: relay),
        },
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
    if (!deafened && defaultTargetPlatform == TargetPlatform.android) {
      unawaited(
        Helper.setSpeakerphoneOnButPreferBluetooth().catchError((Object _) {}),
      );
    }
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
    _traffic.remove(seat);
    _media.remove(seat);
    _relay.remove(seat);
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
    _monitor?.cancel();
    _remoteMuted.clear();
    _beat?.cancel();
    _rejoin?.cancel();
    _rejoin = null;
    if (message.startsWith('Suara ')) message = '';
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
