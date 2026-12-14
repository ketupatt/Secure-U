class Option {
  final String code; // saved in the database
  final String label; // shown to the student
  const Option(this.code, this.label);
}

class IncidentOptions {
  IncidentOptions._();

  static const categories = <Option>[
    Option('sexual_harassment', 'Sexual Harassment'),
    Option('bullying', 'Bullying'),
    Option('theft', 'Theft'),
    Option('safety_threat', 'Safety Threat'),
  ];

  static const locations = <Option>[
    Option('aikol', 'Ahmad Ibrahim Kulliyyah of Laws (AIKOL)'),
    Option('celpad', 'CELPAD'),
    Option('kaed', 'Kulliyyah of Architecture and Environmental Design (KAED)'),
    Option('kenms', 'Kulliyyah of Economics and Management Sciences (KENMS)'),
    Option('koed', 'Kulliyyah of Education (KOED)'),
    Option('koe', 'Kulliyyah of Engineering (KOE)'),
    Option(
      'kict',
      'Kulliyyah of Information and Communication Technology (KICT)',
    ),
    Option(
      'kirkhs',
      'Kulliyyah of Islamic Revealed Knowledge and Human Sciences (KIRKHS)',
    ),
    Option('mh_al_faruq', 'Mahallah Al-Faruq'),
    Option('mh_ali_ibn_abi_talib', 'Mahallah Ali Ibn Abi Talib'),
    Option('mh_aminah', 'Mahallah Aminah'),
    Option('mh_asiah', 'Mahallah Asiah'),
    Option('mh_as_siddiq', 'Mahallah As-Siddiq'),
    Option('mh_bilal_ibn_rabah', 'Mahallah Bilal Ibn Rabah'),
    Option('mh_hafsah', 'Mahallah Hafsah'),
    Option('mh_ruqayyah', 'Mahallah Ruqayyah'),
    Option('mh_uthman_ibn_affan', 'Mahallah Uthman Ibn Affan'),
    Option('mh_zubair_al_awwam', 'Mahallah Zubair Al-Awwam'),
    Option('other', 'Other (describe in description)'), // delete if not wanted
  ];

  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  static String labelFor(List<Option> list, String code) =>
      list.firstWhere((o) => o.code == code).label;

  static List<int> get monthNumbers => [for (var i = 1; i <= 12; i++) i];
  static String monthLabel(int m) => _months[m - 1];

  /// Days in the chosen month. Unknown year counts as a leap year so 29 Feb
  /// is still selectable until the year is picked.
  static int daysInMonth(int? month, int? year) {
    if (month == null) return 31;
    return DateTime(year ?? 2024, month + 1, 0).day;
  }

  static List<int> get years => [
    for (var y = DateTime.now().year; y >= 2020; y--) y,
  ];
}
