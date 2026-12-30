import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ular_tangga/game/models/match_state.dart';
import 'package:ular_tangga/multiplayer/room.dart';
import 'package:ular_tangga/multiplayer/session.dart';
import 'package:ular_tangga/multiplayer/social.dart';
import 'package:ular_tangga/services/audio/sound.dart';
import 'package:ular_tangga/services/storage/settings.dart';

const audioSdp = 'v=0\r\nm=audio 9 UDP/TLS/RTP/SAVPF 111\r\n';

class _VoiceRoom extends Fake implements Online {
  _VoiceRoom(int seat)
    : room = Room({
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
        SharedPreferences.setMockInitialValues({'adult': old});
        final s = Settings(await SharedPreferences.getInstance());
        expect(s.db.containsKey('adult'), isFalse);
        expect(s.roomVoice, isFalse);
        await s.change('roomVoice', true);
        expect(Settings(s.db).roomVoice, isTrue);
      }
    },
  );
  for (final seat in [0, 1]) {
    testWidgets(
      'kursi $seat menegosiasikan audio, bisu, keluar, lalu bergabung kembali',
      (t) async {
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        final online = _VoiceRoom(seat);
        final social = Social(online);
        final calls = <MethodCall>[];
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
                return {'type': kind, 'sdp': audioSdp};
            }
            return null;
          },
        );
        social.start();
        await social.join();
        await t.pump();
        expect(social.speaking, isTrue, reason: social.message);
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
