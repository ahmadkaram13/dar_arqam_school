/// Percentages use the current billed total, rounded half up to whole PKR.
/// Reject an excessive reduction instead of silently changing the request.
int? concessionAmount({
  required int billed,
  required int paid,
  required int value,
  required bool percentage,
}) {
  if (paid < 0 || billed <= paid || value <= 0) return null;
  if (percentage && value > 100) return null;
  final amount = percentage
      ? (billed ~/ 100) * value + ((billed % 100) * value + 50) ~/ 100
      : value;
  if (amount < 1 || amount > 100000000 || amount > billed - paid) {
    return null;
  }
  return amount;
}
