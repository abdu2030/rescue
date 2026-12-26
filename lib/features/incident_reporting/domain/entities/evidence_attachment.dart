enum EvidenceKind { photo, video, voiceNote, audio, document }

/// Where a file came from. Imported files keep no claim about when or where the
/// content was originally captured.
enum EvidenceOrigin { capturedInApp, importedFromDevice }

enum EvidenceVariantKind {
  /// The file exactly as captured or imported.
  original,

  /// A smaller copy without location metadata, intended for relay.
  transfer,

  thumbnail,
}

class EvidenceVariant {
  const EvidenceVariant({
    required this.kind,
    required this.mimeType,
    required this.byteLength,
    required this.contentHash,
    this.width,
    this.height,
  });

  final EvidenceVariantKind kind;
  final String mimeType;
  final int byteLength;

  /// `sha256:` plus the unpadded base64url digest of the unencrypted content.
  final String contentHash;
  final int? width;
  final int? height;
}

/// A file that is already encrypted on this phone and linked to a draft.
class EvidenceAttachment {
  const EvidenceAttachment({
    required this.attachmentId,
    required this.draftId,
    required this.kind,
    required this.origin,
    required this.displayName,
    required this.addedAt,
    required this.variants,
  });

  final String attachmentId;
  final String draftId;
  final EvidenceKind kind;
  final EvidenceOrigin origin;
  final String displayName;
  final DateTime addedAt;
  final List<EvidenceVariant> variants;

  EvidenceVariant? variant(EvidenceVariantKind kind) {
    for (final variant in variants) {
      if (variant.kind == kind) return variant;
    }
    return null;
  }

  bool get hasThumbnail => variant(EvidenceVariantKind.thumbnail) != null;

  /// False when the original was over the limit and only the compressed copy
  /// was kept.
  bool get keepsOriginal => variant(EvidenceVariantKind.original) != null;

  /// Size of the best copy kept on this phone.
  int get byteLength =>
      (variant(EvidenceVariantKind.original) ??
              variant(EvidenceVariantKind.transfer))
          ?.byteLength ??
      0;
}

/// An unencrypted file handed over by the camera, microphone, or a picker.
///
/// The path always points at a temporary copy owned by the app, never at the
/// user's own file, so it is safe to delete once stored.
class CapturedEvidence {
  const CapturedEvidence({
    required this.kind,
    required this.origin,
    required this.path,
    required this.displayName,
  });

  final EvidenceKind kind;
  final EvidenceOrigin origin;
  final String path;
  final String displayName;
}
