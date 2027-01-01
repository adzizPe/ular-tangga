import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ular_tangga/game/models/match_state.dart';
import 'package:ular_tangga/multiplayer/room.dart';
import 'package:ular_tangga/multiplayer/session.dart';
import 'package:ular_tangga/multiplayer/social.dart';
import 'package:ular_tangga/services/audio/sound.dart';
import 'package:ular_tangga/services/storage/settings.dart';
import 'package:ular_tangga/screens/settings/voice_access.dart';

const audioSdp = 'v=0\r\nm=audio 9 UDP/TLS/RTP/SAVPF 111\r\n';

class _VoiceRoom extends Fake implements Online {
  _VoiceRoom(int seat, {String kind = 'private'})
    : room = Room({
        'kind': kind,
        'code': '12345678',
        'hostSeat': 0,
        'seat': seat,
        'capacity': 2,
        'serverTime': 10,
        'expiresAt': 50000,
        'deadline': 30010,
        'revision': 1,
        'status': 'playing',
        'reason': '',
        'game': MatchState.start(2).toJson(),
        'members': [
          for (int i = 0; i < 2; i++)
            {'seat': i, 'name': 'Pemain $i', 'ready': true, 'connected': true},
        ],
      });
  @override
  final Room room;
  @override
  bool connected = true, live = true, saved = true;
  @override
  void Function()? voiceUpdate;
  @override
  void Function(int, String, int)? onEmote;
  String session = '';
  final sent = <Json>[];
  @override
  Future<Json> send(Json data) async {
    sent.add(data);
    if (data['kind'] == 'voice') {
      session = data['enabled'] ? data['session'] : '';
    }
    return {'ok': true};
  }

  @override
  Future<Json> social(int cursor) async => {
    'rtc': {
      'iceServers': [
        {'urls': 'stun:example.test:3478'},
        if (room.public)
          {
            'urls': ['turn:example.test:3478'],
            'credential': 'dummy',
            'username': 'test',
          },
      ],
    },
    'voices': [
      {'seat': room.seat, 'session': session},
      {'seat': 1 - room.seat, 'session': 'other'},
    ],
    'events': [
      if (room.seat == 1 && cursor < 1 && session.isNotEmpty)
        {
          'id': 1,
          'seat': 0,
          'session': 'other',
          'kind': 'signal',
          'toSession': session,
          'description': {'type': 'offer', 'sdp': audioSdp},
        },
    ],
  };
}

void main() {
  test('Verifikasi pengelola suara hanya menerima tanggal lengkap dan sah', () {
    final now = DateTime(2027, 1, 1);
    expect(adultForVoice('01012009', now), isTrue);
    expect(adultForVoice('02012009', now), isFalse);
    expect(adultForVoice('29022008', now), isTrue);
    for (final invalid in [
      '29022009',
      '00000000',
      '99999999',
      '01012028',
      '',
      '123',
      'abcde999',
    ]) {
      expect(adultForVoice(invalid, now), isNull);
    }
  });
  test(
    'Pilihan suara diingat tanpa membuka mode publik secara otomatis',
    () async {
      SharedPreferences.setMockInitialValues({'voice.access.v1': 'invalid'});
      final db = await SharedPreferences.getInstance();
      for (final option in VoiceAccess.values) {
        final s = Settings(db);
        if (option == VoiceAccess.off) expect(s.voiceAccess, VoiceAccess.off);
        expect(await s.setVoiceAccess(option), isTrue);
        expect(
          Settings(db).allowsVoice(public: false),
          option != VoiceAccess.off,
        );
        expect(
          Settings(db).allowsVoice(public: true),
          option == VoiceAccess.all,
        );
      }
    },
  );
  test('obrolan menerima SDP khusus audio dan menolak video serta data', () {
    expect(isVoiceSdp(audioSdp), isTrue);
    for (final kind in ['video', 'application']) {
      expect(
        isVoiceSdp('${audioSdp}m=$kind 9 UDP/TLS/RTP/SAVPF 111\r\n'),
        isFalse,
      );
    }
    expect(isVoiceSdp('v=0\r\n'), isFalse);
  });
  test(
    'pilihan usia lama dibersihkan dan tidak mengaktifkan mikrofon',
    () async {
      for (final old in [true, false]) {
        SharedPreferences.setMockInitialValues({
          'adult': old,
          'roomVoice': true,
        });
        final s = Settings(await SharedPreferences.getInstance());
        expect(s.voiceAccess, VoiceAccess.off);
        expect(s.db.containsKey('adult'), isFalse);
        expect(s.db.containsKey('roomVoice'), isFalse);
      }
    },
  );
  test(
    'Kandidat audio terlambat digabung sekali dan alamat langsung dibuang untuk Arena',
    () {
      const relay = 'candidate:1 1 udp 1 192.0.2.1 3478 typ relay';
      const direct = 'candidate:2 1 udp 1 192.0.2.2 1111 typ host';
      final result = audioDescription(
        '${audioSdp}a=$direct\r\na=end-of-candidates\r\n',
        [relay, relay, direct],
        relay: true,
      );
      expect(result, '${audioSdp}a=$relay\r\na=end-of-candidates\r\n');
      expect(
        () => audioDescription(audioSdp, [direct], relay: true),
        throwsFormatException,
      );
    },
  );
  for (final (seat, kindRoom) in [
    (0, 'private'),
    (1, 'private'),
    (0, 'ranked'),
    (1, 'team'),
  ]) {
    testWidgets(
      '$kindRoom kursi $seat menegosiasikan audio, bisu, keluar, lalu bergabung kembali',
      (t) async {
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        final online = _VoiceRoom(seat, kind: kindRoom);
        final social = Social(online);
        final calls = <MethodCall>[];
        int sent = 0, received = 0;
        final kind = seat == 0 ? 'offer' : 'answer';
        for (final channel in [
          'FlutterWebRTC.Event',
          'FlutterWebRTC/peerConnectionEventpc',
        ]) {
          messenger.setMockMethodCallHandler(
            MethodChannel(channel),
            (_) async => null,
          );
        }
        messenger.setMockMethodCallHandler(
          Sound.channel,
          (c) async => c.method == 'requestMic',
        );
        messenger.setMockMethodCallHandler(
          const MethodChannel('FlutterWebRTC.Method'),
          (c) async {
            calls.add(c);
            switch (c.method) {
              case 'getStats':
                return {
                  'stats': [
                    {
                      'id': 'out',
                      'type': 'outbound-rtp',
                      'timestamp': 1,
                      'values': {'packetsSent': sent, 'kind': 'audio'},
                    },
                    {
                      'id': 'in',
                      'type': 'inbound-rtp',
                      'timestamp': 1,
                      'values': {'packetsReceived': received, 'kind': 'audio'},
                    },
                  ],
                };
              case 'getUserMedia':
                return {
                  'streamId': 'mic',
                  'audioTracks': [
                    {
                      'kind': 'audio',
                      'label': 'mic',
                      'enabled': true,
                      'id': 'track',
                    },
                  ],
                };
              case 'createPeerConnection':
                return {'peerConnectionId': 'pc'};
              case 'addTrack':
                return {
                  'track': {},
                  'senderId': 'sender',
                  'ownsTrack': false,
                  'rtpParameters': {
                    'encodings': [],
                    'headerExtensions': [],
                    'codecs': [],
                    'rtcp': {'reducedSize': true},
                  },
                };
              case 'createOffer':
              case 'createAnswer':
              case 'getLocalDescription':
                return {
                  'type': kind,
                  'sdp':
                      '${audioSdp}a=candidate:1 1 udp 100 192.0.2.1 3478 typ relay\r\n',
                };
            }
            return null;
          },
        );
        social.start();
        await social.join();
        await t.pump();
        expect(social.speaking, isTrue, reason: social.message);
        expect(social.mediaReady, isFalse);
        final config = calls.firstWhere(
          (c) => c.method == 'createPeerConnection',
        );
        expect(
          config.arguments['configuration']['iceTransportPolicy'],
          online.room.public ? 'relay' : 'all',
        );
        final media = calls.firstWhere((c) => c.method == 'getUserMedia');
        expect(media.arguments['constraints']['video'], isFalse);
        final negotiation = calls.singleWhere(
          (c) => c.method == (seat == 0 ? 'createOffer' : 'createAnswer'),
        );
        expect(negotiation.arguments['constraints']['mandatory'], {
          'OfferToReceiveAudio': true,
          'OfferToReceiveVideo': false,
        });
        await t.pump(const Duration(seconds: 7));
        final signal = online.sent.singleWhere((m) => m['kind'] == 'signal');
        expect(signal['description']['type'], kind);
        expect(signal['to'], 1 - seat);
        sent = 12;
        await messenger.handlePlatformMessage(
          'FlutterWebRTC/peerConnectionEventpc',
          const StandardMethodCodec().encodeSuccessEnvelope({
            'event': 'peerConnectionState',
            'state': 'connected',
          }),
          null,
        );
        await t.pump();
        expect(social.mediaReady, isFalse);
        sent = 20;
        received = 15;
        await t.pump(const Duration(seconds: 2));
        expect(social.mediaReady, isTrue);
        await t.pump(const Duration(seconds: 4));
        expect(social.mediaReady, isFalse);
        social.toggleMic();
        await t.pump();
        expect(online.sent.last['muted'], isTrue);
        expect(
          calls
              .lastWhere((c) => c.method == 'mediaStreamTrackSetEnable')
              .arguments['enabled'],
          isFalse,
        );
        social.toggleMic();
        social.toggleSpeaker();
        expect(social.deafened, isTrue);
        final first = online.session;
        social.leave();
        await t.pump();
        expect(social.speaking, isFalse);
        expect(online.session, isEmpty);
        expect(calls.where((c) => c.method == 'trackDispose'), hasLength(1));
        await social.join();
        await t.pump();
        expect(social.speaking, isTrue);
        expect(online.session, isNot(first));
        expect(social.deafened, isFalse);
        social.dispose();
        await t.pump(const Duration(seconds: 7));
        expect(online.voiceUpdate, isNull);
        expect(online.sent.where((e) => e['kind'] == 'signal'), hasLength(1));
        expect(calls.where((c) => c.method == 'trackDispose'), hasLength(2));
      },
    );
  }
}
