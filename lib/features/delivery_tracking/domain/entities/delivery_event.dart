enum DeliveryStage {
  draft,
  savedOnDevice,
  waitingForConnection,
  sharedWithNearbyDevice,
  forwardedThroughMesh,
}

class DeliveryEvent {
  const DeliveryEvent({
    required this.stage,
    required this.title,
    required this.time,
    required this.source,
    required this.note,
  });

  final DeliveryStage stage;
  final String title;
  final String time;
  final String source;
  final String note;
}
