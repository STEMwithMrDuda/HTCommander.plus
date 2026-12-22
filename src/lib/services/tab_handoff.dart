/// Outcome for an explicit request to open a Classic tab from another UI.
enum TabHandoffDisposition {
  select,
  revealAndSelect,
  unavailable,
  unknown,
}

/// Resolves whether a requested tab can be selected, needs to be revealed, or
/// is not available under the current app capabilities/settings.
TabHandoffDisposition tabHandoffDisposition({
  required bool exists,
  required bool available,
  required bool hidden,
}) {
  if (!exists) return TabHandoffDisposition.unknown;
  if (!available) return TabHandoffDisposition.unavailable;
  if (hidden) return TabHandoffDisposition.revealAndSelect;
  return TabHandoffDisposition.select;
}
