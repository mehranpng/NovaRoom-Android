import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:novaroom_android/services/e2ee_service.dart';
import 'package:novaroom_android/services/p256_ecdh.dart';

void main() {
  const webAliceSpki =
      'MFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAESRLCJbshHRLYLTdtuuDVXqRJwVkM31qZL7SFYSgatRUBdUKnjeYR1Z5JopKNDk0LV6DDnE4z0VVlyCv-A2EpOA';
  const webAlicePkcs8 =
      'MIGHAgEAMBMGByqGSM49AgEGCCqGSM49AwEHBG0wawIBAQQg7rM1fn4h67P-9bwLRjIs0otip_mFiUFvqtsLGCsbJ52hRANCAARJEsIluyEdEtgtN2264NVepEnBWQzfWpkvtIVhKBq1FQF1QqeN5hHVnkmiko0OTQtXoMOcTjPRVWXIK_4DYSk4';
  const webBobSpki =
      'MFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAE06cAIgobtuscwsaNYEw-qIL4GJfqc18y-3h2hgUaUVIiChN8MMRa01zX97x3tDkbPIClHdnjt0b_XKA2hG7wFQ';
  const webBobPkcs8 =
      'MIGHAgEAMBMGByqGSM49AgEGCCqGSM49AwEHBG0wawIBAQQg-vc8A_pCcdStLRXebQ3T9UnWwcv28_6QJKHkfZAOqFmhRANCAATTpwAiChu26xzCxo1gTD6ogvgYl-pzXzL7eHaGBRpRUiIKE3wwxFrTXNf3vHe0ORs8gKUd2eO3Rv9coDaEbvAV';
  const webSharedHash = 'oWUrV8kSTaEIULXFJOqv7I631CFrDQHewLab90R8ze4';
  const webPbkdf2Salt = 'SeUtQqY31HGyguM7KYMfoA';
  const webEncryptedPrivateKey =
      'IpPAoxoo_crgej6n9eUPJ7-Q5hYVz3ghwbtHBJc-luZH71mu3vutTXYqg_lqQYCDqyjzIT08zaOBBAxHu1rC8kNC7JGpqDfIj4vr1uMFt_hgkv2CJWNVAm1fK4NO1EXg-GEzPWz4JKZ9dDHic_hmg9kaH1btrT9wBHZqn3bnP6YOuedldsmOAfSPJkaBTDpIAd9En7WWAL2y-aG_AE6g2tt2z_PgxA';
  const webEncV2Text =
      'enc:v2:Z1G-irbxvfvo94pbwYeFJhVVPzEjgzQuzVA3keL39p2WUgnyhAGyuYw0GMohY5ahPbqWjycPGmcdPS5iP2KiLiAM';
  const webNcf3B64 =
      'TkNGM009E61Zwlj9H6lSesae_8uWwpZrmBCuROmrsdoatzx3q5id6hcu3eMtau-A6cFm0teIg26-GhTRM8erjlBDSg';
  const webEncryptedFileKey =
      'enc:v2:F-5kC6Bq_tXkY6vUaVkUOzR3XEvwsdFMHOja6IlXAYEx1YdCVK2OLHJiZFIFZw4IC-F4Le5ZWQ4o13O7_iiuKtI0G4KuuLQ';

  group('E2EE WebCrypto Interoperability', () {
    test('P-256 ECDH computes exact same shared secret hash as WebCrypto', () async {
      final service = E2eeService();
      await service.saveLocalE2EEIdentity('user_alice', webAliceSpki, webAlicePkcs8, persist: false);

      final shared = service.deriveEcdhSharedBytes(webBobSpki);
      expect(shared, isNotNull);
      expect(E2eeService.toBase64Url(shared!), webSharedHash);

      final bobService = E2eeService();
      await bobService.saveLocalE2EEIdentity('user_bob', webBobSpki, webBobPkcs8, persist: false);
      final bobShared = bobService.deriveEcdhSharedBytes(webAliceSpki);
      expect(bobShared, isNotNull);
      expect(E2eeService.toBase64Url(bobShared!), webSharedHash);
    });

    test('Unlocks WebCrypto PBKDF2 wrapped private key bundle', () async {
      final service = E2eeService();
      final ok = await service.unlockE2EEBundleWithPassword(
        'user_alice',
        'TestPass123!',
        {
          'publicKey': webAliceSpki,
          'encryptedPrivateKey': webEncryptedPrivateKey,
          'pbkdf2Salt': webPbkdf2Salt,
        },
      );
      expect(ok, isTrue);
      expect(service.hasActiveIdentity, isTrue);
      final shared = service.deriveEcdhSharedBytes(webBobSpki);
      expect(E2eeService.toBase64Url(shared!), webSharedHash);
    });

    test('Decrypts WebCrypto enc:v2 message and NCF3 image file', () async {
      final service = E2eeService();
      await service.saveLocalE2EEIdentity('user_bob', webBobSpki, webBobPkcs8, persist: false);
      service.peerPublicKeyFetcher = (peerId, token) async {
        if (peerId == 'user_alice') return webAliceSpki;
        return null;
      };

      const chatId = 'chat_user_alice_user_bob';
      final decryptedText = await service.decryptClientText(webEncV2Text, 'tok', 'chat:$chatId');
      expect(decryptedText, 'سلام دنیا! Hello NovaRoom 🔐');

      final rawNcf3 = E2eeService.fromBase64Url(webNcf3B64);
      final decryptedFile = await service.decryptFileBytesClientSide(
        rawNcf3,
        'tok',
        chatId,
        encryptedFileKey: webEncryptedFileKey,
      );
      expect(utf8.decode(decryptedFile), 'PNG_BINARY_IMAGE_PAYLOAD_1234567890');
    });

    test('Round-trip Dart keygen, enc:v1, enc:v2, NCF3 file, NCA1 avatar', () async {
      final alice = E2eeService();
      final bob = E2eeService();

      final aliceGen = await alice.generateUserE2EEBundle('Secret#1234');
      final bobGen = await bob.generateUserE2EEBundle('Secret#5678');

      final unlockedAlice = await alice.unlockE2EEBundleWithPassword(
        'user_a',
        'Secret#1234',
        aliceGen.bundle.toJson(),
      );
      final unlockedBob = await bob.unlockE2EEBundleWithPassword(
        'user_b',
        'Secret#5678',
        bobGen.bundle.toJson(),
      );
      expect(unlockedAlice, isTrue);
      expect(unlockedBob, isTrue);

      alice.peerPublicKeyFetcher = (peerId, _) async => peerId == 'user_b' ? bobGen.bundle.publicKey : null;
      bob.peerPublicKeyFetcher = (peerId, _) async => peerId == 'user_a' ? aliceGen.bundle.publicKey : null;

      const chatId = 'chat_user_a_user_b';
      final encryptedMsg = await alice.encryptChatTextClientSide('سلام تست رمزنگاری!', 't1', chatId);
      expect(encryptedMsg.startsWith('enc:v2:'), isTrue);

      final decryptedMsg = await bob.decryptClientText(encryptedMsg, 't2', 'chat:$chatId');
      expect(decryptedMsg, 'سلام تست رمزنگاری!');

      final v1Cipher = await alice.encryptClientText('Legacy shared message', 't1', 'user-bio:user_a', mode: 'shared');
      expect(v1Cipher.startsWith('enc:v1:'), isTrue);
      final v1Plain = await bob.decryptClientText(v1Cipher, 't2', 'user-bio:user_a');
      expect(v1Plain, 'Legacy shared message');

      final sampleBytes = Uint8List.fromList(List.generate(1024, (i) => i % 251));
      final encPayload = await alice.encryptFileWithRandomKey(sampleBytes, 't1', chatId);
      final decFile = await bob.decryptFileBytesClientSide(
        encPayload.encryptedBytes,
        't2',
        chatId,
        encryptedFileKey: encPayload.encryptedFileKey,
      );
      expect(decFile, equals(sampleBytes));

      final avatarRaw = Uint8List.fromList([1, 2, 3, 4, 5, 6, 7, 8, 9, 10]);
      final encAvatar = await alice.encryptAvatarBytesClientSide(avatarRaw);
      final decAvatar = await bob.decryptAvatarBytesClientSide(encAvatar);
      expect(decAvatar, equals(avatarRaw));

      final kp = P256Ecdh.generateKeyPair();
      expect(kp.spkiDer.length, 91);
      expect(kp.pkcs8Der.length, 138);
    });
  });
}
