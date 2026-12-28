/// Whether [publicKey] is one of the few Ed25519 keys that nobody has a secret
/// for, although a signature that anybody can write fits them.
///
/// These are the points of small order, in every way to write them. Libsodium
/// refuses the same list. A device with such a key could be imitated by
/// everybody.
bool isWeakPublicKey(List<int> publicKey) {
  if (publicKey.length != 32) return true;
  // The highest bit is only a sign, and every sign is weak.
  final hex = [
    ...publicKey.take(31),
    publicKey.last & 0x7f,
  ].map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
  return _weak.contains(hex);
}

const _weak = {
  '0000000000000000000000000000000000000000000000000000000000000000',
  '0100000000000000000000000000000000000000000000000000000000000000',
  '26e8958fc2b227b045c3f489f2ef98f0d5dfac05d3c63339b13802886d53fc05',
  'c7176a703d4dd84fba3c0b760d10670f2a2053fa2c39ccc64ec7fd7792ac037a',
  'ecffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f',
  'edffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f',
  'eeffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f',
};
