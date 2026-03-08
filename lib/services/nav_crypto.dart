import 'dart:convert';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:encrypt/encrypt.dart' as enc;
import 'package:pointycastle/digests/sha3.dart';

class NavCrypto {
  static String sha512Hash(String input) {
    final bytes = utf8.encode(input);
    final digest = sha512.convert(bytes);
    return digest.toString().toUpperCase();
  }

  static String sha3512Hash(String input) {
    final sha3 = SHA3Digest(512);
    final inputBytes = Uint8List.fromList(utf8.encode(input));
    final hash = sha3.process(inputBytes);
    return hash
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join()
        .toUpperCase();
  }

  static String aes128EcbDecrypt(String base64Encoded, String exchangeKey) {
    final keyBytes = utf8.encode(exchangeKey);
    final key = keyBytes.length >= 16
        ? Uint8List.fromList(keyBytes.sublist(0, 16))
        : Uint8List.fromList([
            ...keyBytes,
            ...List.filled(16 - keyBytes.length, 0),
          ]);

    final encKey = enc.Key(key);
    final aes = enc.AES(encKey, mode: enc.AESMode.ecb);
    final encrypted = enc.Encrypted.fromBase64(base64Encoded);
    final decrypted = aes.decrypt(encrypted);
    return utf8.decode(decrypted);
  }
}
