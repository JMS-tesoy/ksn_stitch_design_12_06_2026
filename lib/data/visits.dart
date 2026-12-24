import '../models/listing.dart';

int viewingStatusOrder(String status) => switch (status) {
  'requested' => 0,
  'confirmed' => 1,
  'completed' => 2,
  'cancelled' => 3,
  _ => 4,
};

bool canConfirmViewing(Viewing viewing) => viewing.status == 'requested';

bool canCompleteViewing(Viewing viewing) => viewing.status == 'confirmed';

bool canRescheduleViewing(Viewing viewing) =>
    viewing.status == 'requested' || viewing.status == 'confirmed';

bool canCancelViewing(Viewing viewing) =>
    viewing.status == 'requested' || viewing.status == 'confirmed';

String viewingStatusLabel(Viewing viewing) {
  if (viewing.rescheduledBy == 'advisor') {
    if (viewing.status == 'requested') return 'New time proposed';
    if (viewing.status == 'confirmed') return 'Time updated';
  }
  return switch (viewing.status) {
    'requested' => 'Awaiting confirmation',
    'confirmed' => 'Confirmed',
    'completed' => 'Completed',
    'cancelled' => 'Cancelled',
    _ => viewing.status,
  };
}

List<Viewing> agentViewingsFor(List<Viewing> viewings, String agentId) =>
    viewings.where((viewing) => viewing.agentId == agentId).toList();

List<Viewing> sortViewingsForAgent(Iterable<Viewing> viewings) {
  final sorted = viewings.toList();
  sorted.sort((a, b) {
    final byStatus = viewingStatusOrder(
      a.status,
    ).compareTo(viewingStatusOrder(b.status));
    if (byStatus != 0) return byStatus;
    return '${a.dateKey}T${a.time}'.compareTo('${b.dateKey}T${b.time}');
  });
  return sorted;
}
