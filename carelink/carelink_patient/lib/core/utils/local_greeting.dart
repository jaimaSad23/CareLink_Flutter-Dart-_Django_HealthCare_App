/// Local time rather than server UTC. The overnight period is not morning.
String localGreeting([DateTime? at]) {
  final hour = (at ?? DateTime.now()).toLocal().hour;
  if (hour < 5 || hour >= 21) return 'Good night';
  if (hour < 12) return 'Good morning';
  if (hour < 17) return 'Good afternoon';
  return 'Good evening';
}
