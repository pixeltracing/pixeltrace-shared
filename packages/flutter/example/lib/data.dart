typedef Member = ({String name, String email, String role});

const memberCount = 100;

const _firstNames = [
  'Dana', 'Luis', 'Priya', 'Tomas', 'Amara', //
  'Jonah', 'Mei', 'Selma', 'Idris', 'Clara',
];

const _lastNames = [
  'Whitfield', 'Ortega', 'Raman', 'Lindqvist', 'Okafor', //
  'Brandt', 'Tanaka', 'Haddad', 'Moreau', 'Castell',
];

/// Made-up people, the same on every run.
Member memberAt(int index) {
  final first = _firstNames[index % 10];
  final last = _lastNames[(index ~/ 10 + index) % 10];
  return (
    name: '$first $last',
    email: '${first.toLowerCase()}.${last.toLowerCase()}@example.com',
    role: index == 0
        ? 'Owner'
        : index % 7 == 3
        ? 'Admin'
        : 'Member',
  );
}
