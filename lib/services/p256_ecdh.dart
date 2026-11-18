import 'dart:math';
import 'dart:typed_data';

class P256Point {
  final BigInt x;
  final BigInt y;
  final BigInt z;

  const P256Point(this.x, this.y, this.z);

  bool get isInfinity => z == BigInt.zero;
}

class P256KeyPair {
  final Uint8List privateScalar;
  final Uint8List publicX;
  final Uint8List publicY;
  final Uint8List spkiDer;
  final Uint8List pkcs8Der;

  const P256KeyPair({
    required this.privateScalar,
    required this.publicX,
    required this.publicY,
    required this.spkiDer,
    required this.pkcs8Der,
  });
}

class P256Ecdh {
  static final BigInt _p = BigInt.parse(
    'ffffffff00000001000000000000000000000000ffffffffffffffffffffffff',
    radix: 16,
  );
  static final BigInt _b = BigInt.parse(
    '5ac635d8aa3a93e7b3ebbd55769886bc651d06b0cc53b0f63bce3c3e27d2604b',
    radix: 16,
  );
  static final BigInt _n = BigInt.parse(
    'ffffffff00000000ffffffffffffffffbce6faada7179e84f3b9cac2fc632551',
    radix: 16,
  );
  static final BigInt _gx = BigInt.parse(
    '6b17d1f2e12c4247f8bce6e563a440f277037d812deb33a0f4a13945d898c296',
    radix: 16,
  );
  static final BigInt _gy = BigInt.parse(
    '4fe342e2fe1a7f9b8ee7eb4a7c0f9e162bce33576b315ececbb6406837bf51f5',
    radix: 16,
  );

  static final P256Point _infinity = P256Point(BigInt.zero, BigInt.one, BigInt.zero);
  static final P256Point _generator = P256Point(_gx, _gy, BigInt.one);

  static const List<int> _spkiPrefix = [
    0x30, 0x59, 0x30, 0x13, 0x06, 0x07, 0x2a, 0x86,
    0x48, 0xce, 0x3d, 0x02, 0x01, 0x06, 0x08, 0x2a,
    0x86, 0x48, 0xce, 0x3d, 0x03, 0x01, 0x07, 0x03,
    0x42, 0x00, 0x04,
  ];

  static const List<int> _pkcs8Prefix = [
    0x30, 0x81, 0x87, 0x02, 0x01, 0x00, 0x30, 0x13,
    0x06, 0x07, 0x2a, 0x86, 0x48, 0xce, 0x3d, 0x02,
    0x01, 0x06, 0x08, 0x2a, 0x86, 0x48, 0xce, 0x3d,
    0x03, 0x01, 0x07, 0x04, 0x6d, 0x30, 0x6b, 0x02,
    0x01, 0x01, 0x04, 0x20,
  ];

  static const List<int> _pkcs8Middle = [
    0xa1, 0x44, 0x03, 0x42, 0x00, 0x04,
  ];

  static BigInt _mod(BigInt v) {
    final r = v % _p;
    return r.isNegative ? r + _p : r;
  }

  static P256Point _doublePoint(P256Point pt) {
    if (pt.isInfinity || pt.y == BigInt.zero) return _infinity;
    final y2 = _mod(pt.y * pt.y);
    final s = _mod(BigInt.from(4) * pt.x * y2);
    final z2 = _mod(pt.z * pt.z);
    final m = _mod(BigInt.from(3) * (pt.x - z2) * (pt.x + z2));
    final x3 = _mod(m * m - BigInt.two * s);
    final y4 = _mod(y2 * y2);
    final y3 = _mod(m * (s - x3) - BigInt.from(8) * y4);
    final z3 = _mod(BigInt.two * pt.y * pt.z);
    return P256Point(x3, y3, z3);
  }

  static P256Point _addPoints(P256Point p1, P256Point p2) {
    if (p1.isInfinity) return p2;
    if (p2.isInfinity) return p1;

    final z1z1 = _mod(p1.z * p1.z);
    final z2z2 = _mod(p2.z * p2.z);
    final u1 = _mod(p1.x * z2z2);
    final u2 = _mod(p2.x * z1z1);
    final s1 = _mod(p1.y * p2.z * z2z2);
    final s2 = _mod(p2.y * p1.z * z1z1);

    if (u1 == u2) {
      if (s1 != s2) return _infinity;
      return _doublePoint(p1);
    }

    final h = _mod(u2 - u1);
    final r = _mod(s2 - s1);
    final h2 = _mod(h * h);
    final h3 = _mod(h * h2);
    final v = _mod(u1 * h2);

    final x3 = _mod(r * r - h3 - BigInt.two * v);
    final y3 = _mod(r * (v - x3) - s1 * h3);
    final z3 = _mod(p1.z * p2.z * h);
    return P256Point(x3, y3, z3);
  }

  static P256Point _scalarMultiply(BigInt k, P256Point base) {
    if (k <= BigInt.zero || base.isInfinity) return _infinity;
    var result = _infinity;
    var addend = base;
    var remaining = k;
    while (remaining > BigInt.zero) {
      if (remaining.isOdd) {
        result = _addPoints(result, addend);
      }
      addend = _doublePoint(addend);
      remaining >>= 1;
    }
    return result;
  }

  static (BigInt, BigInt) _toAffine(P256Point pt) {
    if (pt.isInfinity) {
      throw StateError('Point at infinity');
    }
    final zInv = pt.z.modInverse(_p);
    final zInv2 = _mod(zInv * zInv);
    final zInv3 = _mod(zInv2 * zInv);
    return (_mod(pt.x * zInv2), _mod(pt.y * zInv3));
  }

  static bool _isOnCurve(BigInt x, BigInt y) {
    if (x < BigInt.zero || x >= _p || y < BigInt.zero || y >= _p) return false;
    final lhs = _mod(y * y);
    final rhs = _mod(x * x * x - BigInt.from(3) * x + _b);
    return lhs == rhs;
  }

  static BigInt _bytesToBigInt(Uint8List bytes) {
    var result = BigInt.zero;
    for (final byte in bytes) {
      result = (result << 8) | BigInt.from(byte);
    }
    return result;
  }

  static Uint8List _bigIntTo32Bytes(BigInt value) {
    final out = Uint8List(32);
    var v = value;
    for (var i = 31; i >= 0; i--) {
      out[i] = (v & BigInt.from(0xff)).toInt();
      v >>= 8;
    }
    return out;
  }

  static P256KeyPair generateKeyPair([Random? random]) {
    final rng = random ?? Random.secure();
    late BigInt d;
    while (true) {
      final candidate = Uint8List(32);
      for (var i = 0; i < 32; i++) {
        candidate[i] = rng.nextInt(256);
      }
      final val = _bytesToBigInt(candidate);
      if (val >= BigInt.one && val < _n) {
        d = val;
        break;
      }
    }

    final pubPoint = _scalarMultiply(d, _generator);
    final (ax, ay) = _toAffine(pubPoint);

    final dBytes = _bigIntTo32Bytes(d);
    final xBytes = _bigIntTo32Bytes(ax);
    final yBytes = _bigIntTo32Bytes(ay);

    final spki = Uint8List.fromList([..._spkiPrefix, ...xBytes, ...yBytes]);
    final pkcs8 = Uint8List.fromList([
      ..._pkcs8Prefix,
      ...dBytes,
      ..._pkcs8Middle,
      ...xBytes,
      ...yBytes,
    ]);

    return P256KeyPair(
      privateScalar: dBytes,
      publicX: xBytes,
      publicY: yBytes,
      spkiDer: spki,
      pkcs8Der: pkcs8,
    );
  }

  static (BigInt, BigInt) parseSpkiPublicKey(Uint8List spki) {
    if (spki.length == 91) {
      var prefixMatches = true;
      for (var i = 0; i < _spkiPrefix.length; i++) {
        if (spki[i] != _spkiPrefix[i]) {
          prefixMatches = false;
          break;
        }
      }
      if (prefixMatches) {
        final x = _bytesToBigInt(spki.sublist(27, 59));
        final y = _bytesToBigInt(spki.sublist(59, 91));
        if (!_isOnCurve(x, y)) throw ArgumentError('Invalid P-256 public key point');
        return (x, y);
      }
    }
    for (var i = 0; i <= spki.length - 67; i++) {
      if (spki[i] == 0x03 && spki[i + 1] == 0x42 && spki[i + 2] == 0x00 && spki[i + 3] == 0x04) {
        final offset = i + 4;
        if (offset + 64 <= spki.length) {
          final x = _bytesToBigInt(spki.sublist(offset, offset + 32));
          final y = _bytesToBigInt(spki.sublist(offset + 32, offset + 64));
          if (!_isOnCurve(x, y)) throw ArgumentError('Invalid P-256 public key point');
          return (x, y);
        }
      }
    }
    throw ArgumentError('Unsupported SPKI P-256 format');
  }

  static BigInt parsePkcs8PrivateScalar(Uint8List pkcs8) {
    if (pkcs8.length >= 68) {
      var matches = true;
      for (var i = 0; i < _pkcs8Prefix.length; i++) {
        if (pkcs8[i] != _pkcs8Prefix[i]) {
          matches = false;
          break;
        }
      }
      if (matches) {
        final d = _bytesToBigInt(pkcs8.sublist(36, 68));
        if (d >= BigInt.one && d < _n) return d;
      }
    }
    for (var i = 0; i <= pkcs8.length - 36; i++) {
      if (pkcs8[i] == 0x02 &&
          pkcs8[i + 1] == 0x01 &&
          pkcs8[i + 2] == 0x01 &&
          pkcs8[i + 3] == 0x04 &&
          pkcs8[i + 4] == 0x20) {
        final start = i + 5;
        if (start + 32 <= pkcs8.length) {
          final d = _bytesToBigInt(pkcs8.sublist(start, start + 32));
          if (d >= BigInt.one && d < _n) return d;
        }
      }
    }
    throw ArgumentError('Unsupported PKCS8 P-256 private key format');
  }

  static Uint8List computeSharedSecret(Uint8List pkcs8PrivateKey, Uint8List spkiPeerPublicKey) {
    final d = parsePkcs8PrivateScalar(pkcs8PrivateKey);
    final (px, py) = parseSpkiPublicKey(spkiPeerPublicKey);
    final sharedPoint = _scalarMultiply(d, P256Point(px, py, BigInt.one));
    final (sx, _) = _toAffine(sharedPoint);
    return _bigIntTo32Bytes(sx);
  }
}
