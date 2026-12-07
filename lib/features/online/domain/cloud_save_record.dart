/// Verified cloud save record returned by the backend.
final class CloudSaveRecord {
  const CloudSaveRecord({
    required this.slotId,
    required this.regionId,
    required this.schemaVersion,
    required this.updatedAtUtc,
    required this.encryptedPayload,
    required this.checksumSha256,
    this.isFallbackBackup = false,
  });

  final String slotId;
  final String regionId;
  final int schemaVersion;
  final String updatedAtUtc;
  final String encryptedPayload;
  final String checksumSha256;
  final bool isFallbackBackup;
}
