import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto_pkg;
import 'package:cryptography/cryptography.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'p256_ecdh.dart';

class E2eeBundle {
  final String publicKey;
  final String encryptedPrivateKey;
  final String pbkdf2Salt;
  final int keyVersion;

  const E2eeBundle({
    required this.publicKey,
    required this.encryptedPrivateKey,
    required this.pbkdf2Salt,
    this.keyVersion = 1,
  });

  Map<String, dynamic> toJson() => {
        'publicKey': publicKey,
        'encryptedPrivateKey': encryptedPrivateKey,
        'pbkdf2Salt': pbkdf2Salt,
        'keyVersion': keyVersion,
      };

  factory E2eeBundle.fromJson(Map<String, dynamic> json) {
    return E2eeBundle(
      publicKey: (json['publicKey'] ?? '').toString(),
      encryptedPrivateKey: (json['encryptedPrivateKey'] ?? '').toString(),
      pbkdf2Salt: (json['pbkdf2Salt'] ?? '').toString(),
      keyVersion: (json['keyVersion'] is num) ? (json['keyVersion'] as num).toInt() : 1,
    );
  }
}

class EncryptedFilePayload {
  final Uint8List encryptedBytes;
  final String encryptedFileKey;

  const EncryptedFilePayload({
    required this.encryptedBytes,
    required this.encryptedFileKey,
  });
}

typedef PeerPublicKeyFetcher = Future<String?> Function(String peerChatId, String token);
typedef GroupKeysFetcher = Future<Map<String, dynamic>?> Function(String chatId, String token);
typedef GroupKeysUpdater = Future<void> Function(
  String chatId,
  String token,
  Map<String, String> encryptedKeys,
  String senderPublicKey,
  int keyVersion,
);

class E2eeService {
  static const String encPrefixV1 = 'enc:v1:';
  static const String encPrefixV2 = 'enc:v2:';
  static const int encNonceSize = 16;
  static const int encTagSize = 16;
  static const int gcmIvSize = 12;
  static const int pbkdf2Iterations = 100000;
  static const String privStoragePrefix = 'novaroom_e2ee_priv_';
  static const String pubStoragePrefix = 'novaroom_e2ee_pub_';
  static const int groupKeyRefreshMs = 120000;

  static const List<int> fileMagicV3 = [0x4e, 0x43, 0x46, 0x33];
  static const List<int> fileMagicV2 = [0x4e, 0x43, 0x46, 0x32];
  static const List<int> fileMagicV1 = [0x4e, 0x43, 0x46, 0x31];
  static const String fileTextPrefix = 'ncf:v1:';
  static const List<int> avatarMagic = [0x4e, 0x43, 0x41, 0x31];
  static const String avatarTextPrefix = 'nca:v1:';

  static final AesGcm _aesGcm = AesGcm.with256bits();
  static final Random _rng = Random.secure();

  PeerPublicKeyFetcher? peerPublicKeyFetcher;
  GroupKeysFetcher? groupKeysFetcher;
  GroupKeysUpdater? groupKeysUpdater;

  String _activeUserChatId = '';
  Uint8List? _activePrivateKeyPkcs8;
  String _activePublicKeySpki = '';

  final Map<String, Uint8List> _deriveKeyCache = {};
  final Map<String, String> _decryptedTextCache = {};
  final Map<String, String> _peerPublicKeyCache = {};
  final Map<String, Uint8List> _groupRawKeyCache = {};
  final Map<String, int> _groupKeyRefreshAt = {};
  final Map<String, Uint8List> _chatRawAesKeyV2Cache = {};
  final Map<String, Future<Uint8List?>> _chatAesKeyV2Pending = {};
  final Map<String, int> _chatAesKeyV2CheckedAt = {};

  bool get hasActiveIdentity =>
      _activeUserChatId.isNotEmpty && _activePrivateKeyPkcs8 != null && _activePublicKeySpki.isNotEmpty;

  String get activeUserChatId => _activeUserChatId;
  String get activePublicKeySpki => _activePublicKeySpki;

  static String toBase64Url(List<int> bytes) {
    return base64Url.encode(bytes).replaceAll('=', '');
  }

  static Uint8List fromBase64Url(String value) {
    var normalized = value.replaceAll('-', '+').replaceAll('_', '/');
    final rem = normalized.length % 4;
    if (rem != 0) {
      normalized = normalized.padRight(normalized.length + (4 - rem), '=');
    }
    return Uint8List.fromList(base64.decode(normalized));
  }

  static Uint8List randomBytes(int length) {
    final out = Uint8List(length);
    for (var i = 0; i < length; i++) {
      out[i] = _rng.nextInt(256);
    }
    return out;
  }

  static Uint8List sha256Sync(List<int> bytes) {
    return Uint8List.fromList(crypto_pkg.sha256.convert(bytes).bytes);
  }

  static Uint8List hmacTagSync(Uint8List keyBytes, Uint8List payload) {
    final hmac = crypto_pkg.Hmac(crypto_pkg.sha256, keyBytes);
    final digest = hmac.convert(payload).bytes;
    return Uint8List.fromList(digest.sublist(0, encTagSize));
  }

  static Uint8List xorStreamSync(Uint8List data, Uint8List key, Uint8List nonce) {
    final out = Uint8List(data.length);
    var counter = 0;
    var idx = 0;
    final blockInput = Uint8List(key.length + nonce.length + 8);
    blockInput.setRange(0, key.length, key);
    blockInput.setRange(key.length, key.length + nonce.length, nonce);
    final counterView = ByteData.sublistView(blockInput, key.length + nonce.length);

    while (idx < data.length) {
      counterView.setUint32(0, 0, Endian.big);
      counterView.setUint32(4, counter, Endian.big);
      final block = crypto_pkg.sha256.convert(blockInput).bytes;
      final limit = min(block.length, data.length - idx);
      for (var i = 0; i < limit; i++) {
        out[idx + i] = data[idx + i] ^ block[i];
      }
      idx += limit;
      counter += 1;
    }
    return out;
  }

  Uint8List _deriveKey(String material) {
    final cached = _deriveKeyCache[material];
    if (cached != null) return cached;
    final derived = sha256Sync(utf8.encode(material));
    _deriveKeyCache[material] = derived;
    return derived;
  }

  static String _buildLegacyMaterial(String token, String scope) => '$token|$scope';
  static String _buildSharedMaterial(String scope) => 'novaroom-client-shared|$scope';

  static Future<Uint8List> _derivePasswordWrappingKey(String password, Uint8List saltBytes) async {
    final pbkdf2 = Pbkdf2.hmacSha256(iterations: pbkdf2Iterations, bits: 256);
    final secretKey = await pbkdf2.deriveKeyFromPassword(
      password: password,
      nonce: saltBytes,
    );
    return Uint8List.fromList(await secretKey.extractBytes());
  }

  static Future<Uint8List> _aesGcmEncrypt(Uint8List keyBytes, Uint8List iv, Uint8List plain) async {
    final secretBox = await _aesGcm.encrypt(
      plain,
      secretKey: SecretKey(keyBytes),
      nonce: iv,
    );
    final out = Uint8List(secretBox.cipherText.length + secretBox.mac.bytes.length);
    out.setRange(0, secretBox.cipherText.length, secretBox.cipherText);
    out.setRange(secretBox.cipherText.length, out.length, secretBox.mac.bytes);
    return out;
  }

  static Future<Uint8List> _aesGcmDecrypt(Uint8List keyBytes, Uint8List iv, Uint8List cipherWithTag) async {
    if (cipherWithTag.length < encTagSize) {
      throw ArgumentError('Ciphertext too short');
    }
    final cipherLen = cipherWithTag.length - encTagSize;
    final cipherText = cipherWithTag.sublist(0, cipherLen);
    final tag = cipherWithTag.sublist(cipherLen);
    final secretBox = SecretBox(cipherText, nonce: iv, mac: Mac(tag));
    final plain = await _aesGcm.decrypt(
      secretBox,
      secretKey: SecretKey(keyBytes),
    );
    return Uint8List.fromList(plain);
  }

  static Future<({String encryptedPrivateKey, String pbkdf2Salt})> _packWrappedPrivateKey(
    String password,
    Uint8List pkcs8,
  ) async {
    final salt = randomBytes(16);
    final iv = randomBytes(gcmIvSize);
    final wrappingKey = await Isolate.run(() => _derivePasswordWrappingKey(password, salt));
    final encryptedPriv = await _aesGcmEncrypt(wrappingKey, iv, pkcs8);
    final packed = Uint8List(iv.length + encryptedPriv.length);
    packed.setRange(0, iv.length, iv);
    packed.setRange(iv.length, packed.length, encryptedPriv);
    return (
      encryptedPrivateKey: toBase64Url(packed),
      pbkdf2Salt: toBase64Url(salt),
    );
  }

  Future<({E2eeBundle bundle, String privateKeyPkcs8Base64})> generateUserE2EEBundle(String password) async {
    final keyPair = P256Ecdh.generateKeyPair(_rng);
    final wrapped = await _packWrappedPrivateKey(password, keyPair.pkcs8Der);
    return (
      bundle: E2eeBundle(
        publicKey: toBase64Url(keyPair.spkiDer),
        encryptedPrivateKey: wrapped.encryptedPrivateKey,
        pbkdf2Salt: wrapped.pbkdf2Salt,
        keyVersion: 1,
      ),
      privateKeyPkcs8Base64: toBase64Url(keyPair.pkcs8Der),
    );
  }

  Future<E2eeBundle?> rewrapPrivateKeyWithNewPassword(
    String newPassword, {
    String? publicKeySpkiBase64,
    String? privateKeyPkcs8Base64,
    String? userChatId,
  }) async {
    if (_activePrivateKeyPkcs8 == null && userChatId != null && userChatId.isNotEmpty) {
      await loadLocalE2EEIdentity(userChatId);
    }
    final privB64 = (privateKeyPkcs8Base64 != null && privateKeyPkcs8Base64.isNotEmpty)
        ? privateKeyPkcs8Base64
        : (_activePrivateKeyPkcs8 != null ? toBase64Url(_activePrivateKeyPkcs8!) : '');
    final pubB64 = (publicKeySpkiBase64 != null && publicKeySpkiBase64.isNotEmpty)
        ? publicKeySpkiBase64
        : _activePublicKeySpki;
    if (privB64.isEmpty || pubB64.isEmpty) return null;
    final wrapped = await _packWrappedPrivateKey(newPassword, fromBase64Url(privB64));
    return E2eeBundle(
      publicKey: pubB64,
      encryptedPrivateKey: wrapped.encryptedPrivateKey,
      pbkdf2Salt: wrapped.pbkdf2Salt,
      keyVersion: 1,
    );
  }

  Future<List<String>?> decryptRecoveryPhraseWithPrivateKey(
    String? encryptedPhraseB64, {
    String? userChatId,
  }) async {
    if (encryptedPhraseB64 == null || encryptedPhraseB64.isEmpty) return null;
    if (_activePrivateKeyPkcs8 == null && userChatId != null && userChatId.isNotEmpty) {
      await loadLocalE2EEIdentity(userChatId);
    }
    final pkcs8 = _activePrivateKeyPkcs8;
    if (pkcs8 == null) return null;
    try {
      final packed = fromBase64Url(encryptedPhraseB64);
      if (packed.length <= gcmIvSize + encTagSize) return null;
      final iv = packed.sublist(0, gcmIvSize);
      final cipher = packed.sublist(gcmIvSize);
      final prefix = utf8.encode('novaroom-recovery-phrase-v1:');
      final material = Uint8List(prefix.length + pkcs8.length);
      material.setRange(0, prefix.length, prefix);
      material.setRange(prefix.length, material.length, pkcs8);
      final aesKey = sha256Sync(material);
      final plain = await _aesGcmDecrypt(aesKey, iv, cipher);
      final words = utf8
          .decode(plain)
          .trim()
          .split(RegExp(r'\s+'))
          .where((w) => w.isNotEmpty)
          .toList();
      return words.length == 12 ? words : null;
    } catch (_) {
      return null;
    }
  }

  Future<Uint8List?> unlockPrivateKeyWithRecoveryPhrase(
    List<String> words,
    String? recoveryEncryptedPrivateKey,
    String? recoverySalt,
  ) async {
    if (recoveryEncryptedPrivateKey == null ||
        recoveryEncryptedPrivateKey.isEmpty ||
        recoverySalt == null ||
        recoverySalt.isEmpty) {
      return null;
    }
    final normalized = words
        .map((w) => w.trim().toLowerCase())
        .where((w) => w.isNotEmpty)
        .toList();
    if (normalized.length != 12) return null;
    final wordRe = RegExp(r'^[a-z]+$');
    if (normalized.any((w) => !wordRe.hasMatch(w))) return null;
    try {
      final mnemonic = normalized.join(' ');
      final salt = fromBase64Url(recoverySalt);
      final packed = fromBase64Url(recoveryEncryptedPrivateKey);
      if (packed.length <= gcmIvSize + encTagSize) return null;
      final iv = packed.sublist(0, gcmIvSize);
      final cipher = packed.sublist(gcmIvSize);
      final wrappingKey = await Isolate.run(() => _derivePasswordWrappingKey(mnemonic, salt));
      return await _aesGcmDecrypt(wrappingKey, iv, cipher);
    } catch (_) {
      return null;
    }
  }

  Future<E2eeBundle?> rewrapPrivateKeyWithRecoveryPhrase({
    required List<String> words,
    required String newPassword,
    required String? publicKey,
    required String? recoveryEncryptedPrivateKey,
    required String? recoverySalt,
  }) async {
    if (publicKey == null || publicKey.isEmpty) return null;
    final pkcs8 = await unlockPrivateKeyWithRecoveryPhrase(
      words,
      recoveryEncryptedPrivateKey,
      recoverySalt,
    );
    if (pkcs8 == null) return null;
    final wrapped = await _packWrappedPrivateKey(newPassword, pkcs8);
    return E2eeBundle(
      publicKey: publicKey,
      encryptedPrivateKey: wrapped.encryptedPrivateKey,
      pbkdf2Salt: wrapped.pbkdf2Salt,
      keyVersion: 1,
    );
  }

  Future<bool> unlockE2EEBundleWithPassword(
    String userChatId,
    String password,
    Map<String, dynamic>? bundle,
  ) async {
    if (bundle == null) return false;
    final pub = (bundle['publicKey'] ?? '').toString();
    final encPriv = (bundle['encryptedPrivateKey'] ?? '').toString();
    final saltStr = (bundle['pbkdf2Salt'] ?? '').toString();
    if (pub.isEmpty || encPriv.isEmpty || saltStr.isEmpty) return false;
    try {
      final salt = fromBase64Url(saltStr);
      final packed = fromBase64Url(encPriv);
      if (packed.length <= gcmIvSize + encTagSize) return false;
      final iv = packed.sublist(0, gcmIvSize);
      final cipher = packed.sublist(gcmIvSize);
      final wrappingKey = await Isolate.run(() => _derivePasswordWrappingKey(password, salt));
      final pkcs8 = await _aesGcmDecrypt(wrappingKey, iv, cipher);
      await saveLocalE2EEIdentity(userChatId, pub, toBase64Url(pkcs8));
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> saveLocalE2EEIdentity(
    String userChatId,
    String publicKeyBase64,
    String privateKeyPkcs8Base64, {
    bool persist = true,
  }) async {
    _activeUserChatId = userChatId;
    _activePublicKeySpki = publicKeyBase64;
    _activePrivateKeyPkcs8 = fromBase64Url(privateKeyPkcs8Base64);
    _chatRawAesKeyV2Cache.clear();
    _chatAesKeyV2Pending.clear();
    _groupRawKeyCache.clear();
    _groupKeyRefreshAt.clear();
    _decryptedTextCache.clear();
    if (!persist) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('$privStoragePrefix$userChatId', privateKeyPkcs8Base64);
      await prefs.setString('$pubStoragePrefix$userChatId', publicKeyBase64);
    } catch (_) {}
  }

  Future<bool> loadLocalE2EEIdentity(String userChatId) async {
    if (userChatId.isEmpty) return false;
    if (_activeUserChatId == userChatId && _activePrivateKeyPkcs8 != null && _activePublicKeySpki.isNotEmpty) {
      return true;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final priv = prefs.getString('$privStoragePrefix$userChatId');
      final pub = prefs.getString('$pubStoragePrefix$userChatId');
      if (priv != null && priv.isNotEmpty && pub != null && pub.isNotEmpty) {
        _activeUserChatId = userChatId;
        _activePublicKeySpki = pub;
        _activePrivateKeyPkcs8 = fromBase64Url(priv);
        _chatRawAesKeyV2Cache.clear();
        _chatAesKeyV2Pending.clear();
        return true;
      }
    } catch (_) {}
    return false;
  }

  Future<void> clearLocalE2EEIdentity([String? userChatId]) async {
    final targets = <String>{};
    if (userChatId != null && userChatId.isNotEmpty) targets.add(userChatId);
    if (_activeUserChatId.isNotEmpty) targets.add(_activeUserChatId);
    _activeUserChatId = '';
    _activePublicKeySpki = '';
    _activePrivateKeyPkcs8 = null;
    _chatRawAesKeyV2Cache.clear();
    _chatAesKeyV2Pending.clear();
    _groupRawKeyCache.clear();
    _groupKeyRefreshAt.clear();
    _decryptedTextCache.clear();
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final target in targets) {
        await prefs.remove('$privStoragePrefix$target');
        await prefs.remove('$pubStoragePrefix$target');
      }
    } catch (_) {}
  }

  void registerPeerPublicKey(String userChatId, String? publicKeyBase64) {
    if (userChatId.isNotEmpty && publicKeyBase64 != null && publicKeyBase64.isNotEmpty) {
      _peerPublicKeyCache[userChatId] = publicKeyBase64;
    }
  }

  Uint8List? deriveEcdhSharedBytes(String peerPublicKeySpkiB64) {
    if (_activePrivateKeyPkcs8 == null || peerPublicKeySpkiB64.isEmpty) return null;
    try {
      final peerSpki = fromBase64Url(peerPublicKeySpkiB64);
      final bits = P256Ecdh.computeSharedSecret(_activePrivateKeyPkcs8!, peerSpki);
      return sha256Sync(bits);
    } catch (_) {
      return null;
    }
  }

  String _directPeerChatId(String chatId) {
    if (!chatId.startsWith('chat_')) return '';
    final parts = chatId.substring('chat_'.length).split('_user_');
    if (parts.length != 2) return '';
    final id1 = parts[0].startsWith('user_') ? parts[0] : 'user_${parts[0]}';
    final id2 = 'user_${parts[1]}';
    return id1 == _activeUserChatId ? id2 : id1;
  }

  Future<String?> _fetchPeerPublicKey(String peerId, String token) async {
    final cached = _peerPublicKeyCache[peerId];
    if (cached != null && cached.isNotEmpty) return cached;
    if (token.isEmpty || peerPublicKeyFetcher == null) return null;
    try {
      final pub = await peerPublicKeyFetcher!(peerId, token);
      if (pub != null && pub.isNotEmpty) {
        _peerPublicKeyCache[peerId] = pub;
        return pub;
      }
    } catch (_) {}
    return null;
  }

  Future<Uint8List?> _resolveOrInitGroupKey(String chatId, String token) async {
    final cached = _groupRawKeyCache[chatId];
    final lastChecked = _groupKeyRefreshAt[chatId] ?? 0;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    if (cached != null && nowMs - lastChecked < groupKeyRefreshMs) return cached;
    if (token.isEmpty || _activePrivateKeyPkcs8 == null || _activePublicKeySpki.isEmpty || groupKeysFetcher == null) {
      return cached;
    }

    try {
      final data = await groupKeysFetcher!(chatId, token);
      if (data == null) return cached;

      final rawMembers = data['memberPublicKeys'];
      final memberPublicKeys = <String, String>{};
      if (rawMembers is Map) {
        rawMembers.forEach((k, v) {
          if (k != null && v != null && v.toString().isNotEmpty) {
            memberPublicKeys[k.toString()] = v.toString();
          }
        });
      }

      Uint8List? groupKey = cached;
      var nextKeyVersion = (data['keyVersion'] is num) ? (data['keyVersion'] as num).toInt() : 1;
      var forceRewrapAll = false;

      final myEncryptedKey = data['myEncryptedKey']?.toString() ?? '';
      final topSenderPub = data['senderPublicKey']?.toString() ?? '';

      if (myEncryptedKey.isNotEmpty) {
        try {
          final dotIdx = myEncryptedKey.indexOf('.');
          final entrySenderPub = dotIdx > 0 ? myEncryptedKey.substring(0, dotIdx) : topSenderPub;
          final entryCipherB64 = dotIdx > 0 ? myEncryptedKey.substring(dotIdx + 1) : myEncryptedKey;
          final shared = entrySenderPub.isNotEmpty ? deriveEcdhSharedBytes(entrySenderPub) : null;
          final packed = fromBase64Url(entryCipherB64);
          if (shared != null && packed.length > gcmIvSize + encTagSize) {
            final iv = packed.sublist(0, gcmIvSize);
            final cipher = packed.sublist(gcmIvSize);
            groupKey = await _aesGcmDecrypt(shared, iv, cipher);
          }
        } catch (_) {
          groupKey = randomBytes(32);
          nextKeyVersion += 1;
          forceRewrapAll = true;
        }
      } else if (topSenderPub.isEmpty && groupKey == null) {
        groupKey = randomBytes(32);
        forceRewrapAll = true;
      }

      if (groupKey == null) return null;
      _groupRawKeyCache[chatId] = groupKey;
      _groupKeyRefreshAt[chatId] = DateTime.now().millisecondsSinceEpoch;

      final rawMissing = data['missingMemberIds'];
      final missingIds = (forceRewrapAll || topSenderPub.isEmpty)
          ? memberPublicKeys.keys.toList()
          : (rawMissing is List ? rawMissing.map((e) => e.toString()).toList() : <String>[]);

      if (missingIds.isNotEmpty && groupKeysUpdater != null) {
        final encryptedKeys = <String, String>{};
        for (final uid in missingIds) {
          final pub = memberPublicKeys[uid];
          if (pub == null || pub.isEmpty) continue;
          final shared = deriveEcdhSharedBytes(pub);
          if (shared == null) continue;
          final iv = randomBytes(gcmIvSize);
          final cipher = await _aesGcmEncrypt(shared, iv, groupKey);
          final packed = Uint8List(iv.length + cipher.length);
          packed.setRange(0, iv.length, iv);
          packed.setRange(iv.length, packed.length, cipher);
          encryptedKeys[uid] = '$_activePublicKeySpki.${toBase64Url(packed)}';
        }
        if (encryptedKeys.isNotEmpty) {
          await groupKeysUpdater!(chatId, token, encryptedKeys, _activePublicKeySpki, nextKeyVersion);
        }
      }

      return groupKey;
    } catch (_) {
      return cached;
    }
  }

  void invalidateGroupE2EECache([String? chatId]) {
    if (chatId != null && chatId.isNotEmpty) {
      _groupKeyRefreshAt.remove(chatId);
      _chatAesKeyV2CheckedAt.remove(chatId);
      _chatRawAesKeyV2Cache.remove(chatId);
      _chatAesKeyV2Pending.remove(chatId);
    } else {
      _groupKeyRefreshAt.clear();
      _chatAesKeyV2CheckedAt.clear();
      _chatRawAesKeyV2Cache.clear();
      _chatAesKeyV2Pending.clear();
    }
  }

  Future<bool> syncGroupE2EEKeys(String chatId, String token) async {
    if (!chatId.startsWith('grp_') || token.isEmpty) return false;
    invalidateGroupE2EECache(chatId);
    final key = await resolveChatAesKeyBytesV2(chatId, token);
    return key != null;
  }

  Future<Uint8List?> resolveChatAesKeyBytesV2(String chatId, String token) async {
    if (chatId.isEmpty || _activePrivateKeyPkcs8 == null) return null;
    final cached = _chatRawAesKeyV2Cache[chatId];
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    if (cached != null &&
        (!chatId.startsWith('grp_') || nowMs - (_chatAesKeyV2CheckedAt[chatId] ?? 0) < groupKeyRefreshMs)) {
      return cached;
    }
    final running = _chatAesKeyV2Pending[chatId];
    if (running != null) return running;

    final pending = () async {
      Uint8List? rawKeyBytes;
      if (chatId.startsWith('saved_messages_')) {
        final idBytes = utf8.encode(chatId);
        final seed = Uint8List(_activePrivateKeyPkcs8!.length + idBytes.length);
        seed.setRange(0, _activePrivateKeyPkcs8!.length, _activePrivateKeyPkcs8!);
        seed.setRange(_activePrivateKeyPkcs8!.length, seed.length, idBytes);
        rawKeyBytes = sha256Sync(seed);
      } else if (chatId == 'official-channel') {
        rawKeyBytes = sha256Sync(utf8.encode('novaroom-official-channel-v2'));
      } else if (chatId.startsWith('chat_')) {
        final peerId = _directPeerChatId(chatId);
        if (peerId.isNotEmpty) {
          final peerPub = await _fetchPeerPublicKey(peerId, token);
          if (peerPub != null) {
            rawKeyBytes = deriveEcdhSharedBytes(peerPub);
          }
        }
      } else if (chatId.startsWith('grp_')) {
        rawKeyBytes = await _resolveOrInitGroupKey(chatId, token);
      }

      if (rawKeyBytes == null) return null;
      _chatRawAesKeyV2Cache[chatId] = rawKeyBytes;
      _chatAesKeyV2CheckedAt[chatId] = DateTime.now().millisecondsSinceEpoch;
      return rawKeyBytes;
    }();

    _chatAesKeyV2Pending[chatId] = pending;
    try {
      return await pending;
    } finally {
      _chatAesKeyV2Pending.remove(chatId);
    }
  }

  Future<String> encryptClientText(
    String plain,
    String token,
    String scope, {
    String mode = 'legacy',
  }) async {
    if (plain.isEmpty) return '';
    try {
      final material = mode == 'shared' ? _buildSharedMaterial(scope) : _buildLegacyMaterial(token, scope);
      final key = _deriveKey(material);
      final nonce = randomBytes(encNonceSize);
      final plainBytes = Uint8List.fromList(utf8.encode(plain));
      final encrypted = xorStreamSync(plainBytes, key, nonce);
      final full = Uint8List(nonce.length + encrypted.length + encTagSize);
      full.setRange(0, nonce.length, nonce);
      full.setRange(nonce.length, nonce.length + encrypted.length, encrypted);
      final tag = hmacTagSync(key, full.sublist(0, nonce.length + encrypted.length));
      full.setRange(nonce.length + encrypted.length, full.length, tag);
      return '$encPrefixV1${toBase64Url(full)}';
    } catch (_) {
      return plain;
    }
  }

  Future<String> decryptClientText(String cipher, String token, String scope) async {
    if (cipher.isEmpty) return '';
    if (!cipher.startsWith(encPrefixV1) && !cipher.startsWith(encPrefixV2)) return cipher;

    final cacheKey = '$scope|$cipher';
    final cachedPlain = _decryptedTextCache[cacheKey];
    if (cachedPlain != null) return cachedPlain;

    if (cipher.startsWith(encPrefixV2)) {
      final chatId = scope.startsWith('chat:') ? scope.substring(5) : '';
      final keyBytes = await resolveChatAesKeyBytesV2(chatId, token);
      if (keyBytes == null) return cipher;
      try {
        final raw = fromBase64Url(cipher.substring(encPrefixV2.length));
        if (raw.length < gcmIvSize + encTagSize) return cipher;
        final iv = raw.sublist(0, gcmIvSize);
        final body = raw.sublist(gcmIvSize);
        final plain = await _aesGcmDecrypt(keyBytes, iv, body);
        final decoded = utf8.decode(plain);
        _cacheDecryptedText(cacheKey, decoded);
        return decoded;
      } catch (_) {
        return cipher;
      }
    }

    try {
      final raw = fromBase64Url(cipher.substring(encPrefixV1.length));
      if (raw.length < encNonceSize + encTagSize) return '';
      final nonce = raw.sublist(0, encNonceSize);
      final body = raw.sublist(encNonceSize, raw.length - encTagSize);
      final tag = raw.sublist(raw.length - encTagSize);
      final nonceAndBody = raw.sublist(0, raw.length - encTagSize);

      final candidateMaterials = [
        _buildSharedMaterial(scope),
        _buildLegacyMaterial(token, scope),
      ];

      for (final material in candidateMaterials) {
        final key = _deriveKey(material);
        final expectedTag = hmacTagSync(key, nonceAndBody);
        if (_constantTimeEquals(tag, expectedTag)) {
          final plainBytes = xorStreamSync(body, key, nonce);
          final decoded = utf8.decode(plainBytes);
          _cacheDecryptedText(cacheKey, decoded);
          return decoded;
        }
      }
      return cipher;
    } catch (_) {
      return cipher;
    }
  }

  void _cacheDecryptedText(String cacheKey, String plain) {
    if (_decryptedTextCache.length > 4000) {
      _decryptedTextCache.remove(_decryptedTextCache.keys.first);
    }
    _decryptedTextCache[cacheKey] = plain;
  }

  void clearDecryptedTextCache() {
    _decryptedTextCache.clear();
  }

  Future<Map<String, dynamic>> decryptMessageMap(
    Map<String, dynamic> message,
    String token,
    String chatId,
  ) async {
    final scope = 'chat:$chatId';
    final next = Map<String, dynamic>.from(message);

    if (next['text'] is String) {
      next['text'] = await decryptClientText(next['text'] as String, token, scope);
    }
    final replyTo = next['replyTo'];
    if (replyTo is Map && replyTo['text'] is String) {
      final replyMap = Map<String, dynamic>.from(replyTo);
      replyMap['text'] = await decryptClientText(replyMap['text'] as String, token, scope);
      next['replyTo'] = replyMap;
    }
    if (next['reasoningContent'] is String) {
      next['reasoningContent'] = await decryptClientText(next['reasoningContent'] as String, token, scope);
    }
    if (next['searchSources'] is String) {
      final decSources = await decryptClientText(next['searchSources'] as String, token, scope);
      try {
        final parsed = jsonDecode(decSources);
        next['searchSources'] = parsed is List ? parsed : [];
      } catch (_) {
        next['searchSources'] = [];
      }
    }
    return next;
  }

  Future<String> encryptChatTextClientSide(String text, String token, String chatId) async {
    if (text.isEmpty) return '';
    if (chatId.startsWith('grp_')) {
      _groupKeyRefreshAt.remove(chatId);
      _chatAesKeyV2CheckedAt.remove(chatId);
    }
    final keyBytes = await resolveChatAesKeyBytesV2(chatId, token);
    if (keyBytes != null) {
      try {
        final iv = randomBytes(gcmIvSize);
        final encrypted = await _aesGcmEncrypt(
          keyBytes,
          iv,
          Uint8List.fromList(utf8.encode(text)),
        );
        final packed = Uint8List(iv.length + encrypted.length);
        packed.setRange(0, iv.length, iv);
        packed.setRange(iv.length, packed.length, encrypted);
        return '$encPrefixV2${toBase64Url(packed)}';
      } catch (_) {}
    }
    return encryptClientText(text, token, 'chat:$chatId', mode: 'shared');
  }

  static final RegExp _mentionExtractRe = RegExp(r'(?<![A-Za-z0-9_])@([A-Za-z0-9_]*[A-Za-z][A-Za-z0-9_]*)');

  static List<String> extractMentionedUsernames(String plainText) {
    if (plainText.isEmpty) return const [];
    final seen = <String>{};
    for (final match in _mentionExtractRe.allMatches(plainText)) {
      final group = match.group(1);
      if (group != null && group.isNotEmpty) {
        seen.add(group.toLowerCase());
      }
      if (seen.length >= 30) break;
    }
    return seen.toList();
  }

  Future<String> encryptBioClientSide(String bio, String token, String chatId) {
    return encryptClientText(bio, token, 'user-bio:$chatId', mode: 'shared');
  }

  Future<String> decryptBioClientSide(String bio, String token, String chatId) {
    return decryptClientText(bio, token, 'user-bio:$chatId');
  }

  static bool _hasMagic(Uint8List raw, List<int> magic) {
    if (raw.length < magic.length) return false;
    for (var i = 0; i < magic.length; i++) {
      if (raw[i] != magic[i]) return false;
    }
    return true;
  }

  static bool _hasAsciiPrefix(Uint8List raw, String prefix) {
    if (raw.length < prefix.length) return false;
    for (var i = 0; i < prefix.length; i++) {
      if (raw[i] != prefix.codeUnitAt(i)) return false;
    }
    return true;
  }

  static bool _constantTimeEquals(Uint8List a, Uint8List b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }

  bool isEncryptedFilePayload(Uint8List raw) {
    if (raw.isEmpty) return false;
    return _hasMagic(raw, fileMagicV3) ||
        _hasMagic(raw, fileMagicV2) ||
        _hasMagic(raw, fileMagicV1) ||
        _hasAsciiPrefix(raw, fileTextPrefix);
  }

  Future<EncryptedFilePayload> encryptFileWithRandomKey(
    Uint8List plain,
    String token,
    String chatId,
  ) async {
    final fileKey = randomBytes(32);
    final iv = randomBytes(gcmIvSize);
    final encryptedBytes = plain.length > 65536
        ? await Isolate.run(() => _encryptNcf3Bytes(plain, fileKey, iv))
        : await _encryptNcf3Bytes(plain, fileKey, iv);
    final encryptedFileKey = await encryptChatTextClientSide(toBase64Url(fileKey), token, chatId);
    return EncryptedFilePayload(
      encryptedBytes: encryptedBytes,
      encryptedFileKey: encryptedFileKey,
    );
  }

  static Future<Uint8List> _encryptNcf3Bytes(Uint8List plain, Uint8List fileKey, Uint8List iv) async {
    final encrypted = await _aesGcmEncrypt(fileKey, iv, plain);
    final full = Uint8List(fileMagicV3.length + iv.length + encrypted.length);
    full.setRange(0, fileMagicV3.length, fileMagicV3);
    full.setRange(fileMagicV3.length, fileMagicV3.length + iv.length, iv);
    full.setRange(fileMagicV3.length + iv.length, full.length, encrypted);
    return full;
  }

  Future<Uint8List> encryptFileBytesClientSide(Uint8List plain, String chatId) async {
    if (plain.isEmpty) return plain;
    final key = _deriveKey(_buildSharedMaterial('chat:$chatId'));
    final iv = randomBytes(gcmIvSize);
    if (plain.length > 65536) {
      return Isolate.run(() => _encryptNcf2Bytes(plain, key, iv));
    }
    return _encryptNcf2Bytes(plain, key, iv);
  }

  static Future<Uint8List> _encryptNcf2Bytes(Uint8List plain, Uint8List key, Uint8List iv) async {
    final encrypted = await _aesGcmEncrypt(key, iv, plain);
    final full = Uint8List(fileMagicV2.length + iv.length + encrypted.length);
    full.setRange(0, fileMagicV2.length, fileMagicV2);
    full.setRange(fileMagicV2.length, fileMagicV2.length + iv.length, iv);
    full.setRange(fileMagicV2.length + iv.length, full.length, encrypted);
    return full;
  }

  Future<Uint8List> decryptFileBytesClientSide(
    Uint8List raw,
    String token,
    String chatId, {
    String? encryptedFileKey,
  }) async {
    if (raw.isEmpty) return raw;
    final scope = 'chat:$chatId';

    if (_hasMagic(raw, fileMagicV3)) {
      if (encryptedFileKey == null || encryptedFileKey.isEmpty) return raw;
      try {
        final fileKeyB64 = await decryptClientText(encryptedFileKey, token, scope);
        if (fileKeyB64.isEmpty || fileKeyB64.startsWith('enc:')) return raw;
        final fileKey = fromBase64Url(fileKeyB64);
        if (fileKey.length != 32) return raw;
        if (raw.length < fileMagicV3.length + gcmIvSize + encTagSize) return raw;
        final iv = raw.sublist(fileMagicV3.length, fileMagicV3.length + gcmIvSize);
        final body = raw.sublist(fileMagicV3.length + gcmIvSize);
        if (body.length > 65536) {
          return await Isolate.run(() => _aesGcmDecrypt(fileKey, iv, body));
        }
        return await _aesGcmDecrypt(fileKey, iv, body);
      } catch (_) {
        return raw;
      }
    }

    if (_hasMagic(raw, fileMagicV2)) {
      if (raw.length < fileMagicV2.length + gcmIvSize + encTagSize) return raw;
      try {
        final iv = raw.sublist(fileMagicV2.length, fileMagicV2.length + gcmIvSize);
        final body = raw.sublist(fileMagicV2.length + gcmIvSize);
        final key = _deriveKey(_buildSharedMaterial(scope));
        if (body.length > 65536) {
          return await Isolate.run(() => _aesGcmDecrypt(key, iv, body));
        }
        return await _aesGcmDecrypt(key, iv, body);
      } catch (_) {
        return raw;
      }
    }

    Uint8List? packed;
    if (_hasMagic(raw, fileMagicV1)) {
      packed = raw.sublist(fileMagicV1.length);
    } else if (_hasAsciiPrefix(raw, fileTextPrefix)) {
      try {
        packed = fromBase64Url(utf8.decode(raw.sublist(fileTextPrefix.length)));
      } catch (_) {
        packed = null;
      }
    }
    if (packed == null || packed.length < encNonceSize + encTagSize) return raw;

    try {
      final key = _deriveKey(_buildSharedMaterial(scope));
      final p = packed;
      if (p.length > 65536) {
        return await Isolate.run<Uint8List?>(() => _decryptXorPacked(p, key)) ?? raw;
      }
      return _decryptXorPacked(p, key) ?? raw;
    } catch (_) {
      return raw;
    }
  }

  static Uint8List? _decryptXorPacked(Uint8List packed, Uint8List key) {
    final nonce = packed.sublist(0, encNonceSize);
    final body = packed.sublist(encNonceSize, packed.length - encTagSize);
    final tag = packed.sublist(packed.length - encTagSize);
    final expectedTag = hmacTagSync(key, packed.sublist(0, packed.length - encTagSize));
    if (!_constantTimeEquals(tag, expectedTag)) return null;
    return xorStreamSync(body, key, nonce);
  }

  Future<Uint8List> encryptAvatarBytesClientSide(Uint8List plain) async {
    if (plain.isEmpty) return plain;
    try {
      final key = _deriveKey(_buildSharedMaterial('profile-avatar:shared'));
      final nonce = randomBytes(encNonceSize);
      if (plain.length > 65536) {
        return await Isolate.run(() => _encryptAvatarSync(plain, key, nonce));
      }
      return _encryptAvatarSync(plain, key, nonce);
    } catch (_) {
      return plain;
    }
  }

  static Uint8List _encryptAvatarSync(Uint8List plain, Uint8List key, Uint8List nonce) {
    final encrypted = xorStreamSync(plain, key, nonce);
    final nonceAndEncrypted = Uint8List(nonce.length + encrypted.length);
    nonceAndEncrypted.setRange(0, nonce.length, nonce);
    nonceAndEncrypted.setRange(nonce.length, nonceAndEncrypted.length, encrypted);
    final tag = hmacTagSync(key, nonceAndEncrypted);
    final full = Uint8List(avatarMagic.length + nonce.length + encrypted.length + tag.length);
    full.setRange(0, avatarMagic.length, avatarMagic);
    full.setRange(avatarMagic.length, avatarMagic.length + nonce.length, nonce);
    full.setRange(avatarMagic.length + nonce.length, avatarMagic.length + nonce.length + encrypted.length, encrypted);
    full.setRange(avatarMagic.length + nonce.length + encrypted.length, full.length, tag);
    return full;
  }

  Future<Uint8List> decryptAvatarBytesClientSide(Uint8List raw) async {
    if (raw.isEmpty) return raw;
    Uint8List? packed;
    if (_hasMagic(raw, avatarMagic)) {
      packed = raw.sublist(avatarMagic.length);
    } else if (_hasAsciiPrefix(raw, avatarTextPrefix)) {
      try {
        packed = fromBase64Url(utf8.decode(raw.sublist(avatarTextPrefix.length)));
      } catch (_) {
        packed = null;
      }
    }
    if (packed == null || packed.length < encNonceSize + encTagSize) return raw;

    try {
      final key = _deriveKey(_buildSharedMaterial('profile-avatar:shared'));
      final p = packed;
      if (p.length > 65536) {
        return await Isolate.run<Uint8List?>(() => _decryptXorPacked(p, key)) ?? raw;
      }
      return _decryptXorPacked(p, key) ?? raw;
    } catch (_) {
      return raw;
    }
  }
}
