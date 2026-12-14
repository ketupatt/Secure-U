import 'package:flutter/foundation.dart';

/// Change this to your real support address before release.
const String kSupportEmail = 'support@secureu.example';

/// Confirm this number with the university before release.
const int kDeletionDays =
    30; // delete account data this many days after a request

/// true = Bahasa Melayu, false = English. Starts from the phone's language.
final ValueNotifier<bool> legalMalay = ValueNotifier(
  PlatformDispatcher.instance.locale.languageCode == 'ms',
);

enum LegalType { privacy, terms, about }

class LegalSection {
  final String title;
  final String body;
  const LegalSection(this.title, this.body);
}

class LegalDoc {
  final String title;
  final String intro;
  final bool numbered;
  final List<LegalSection> sections;
  const LegalDoc(this.title, this.intro, this.sections, {this.numbered = true});
}

class LegalText {
  LegalText._();

  static String get updated => legalMalay.value
      ? 'Dikemas kini: 9 Disember 2026'
      : 'Last updated: 9 December 2026';

  static LegalDoc doc(LegalType type, bool ms) => switch (type) {
    LegalType.privacy => ms ? _privacyMs : _privacyEn,
    LegalType.terms => ms ? _termsMs : _termsEn,
    LegalType.about => ms ? _aboutMs : _aboutEn,
  };

  // ───────────────────────── English ─────────────────────────

  static const _privacyEn = LegalDoc(
    'Privacy Policy',
    "We care about your privacy. This page explains what "
        "SecuredU collects and why. It follows Malaysia's Personal Data "
        "Protection Act 2010 (PDPA).",
    [
      LegalSection(
        'What We Collect',
        '• Account: name, email, phone number, profile photo, account type, '
            'and matric number or staff ID (students and staff only).\n'
            '• Reports: title, category (Sexual Harassment, Bullying, Theft '
            'or Safety Threat), place on campus, date and time, description, '
            'and up to 5 photos, files or audio recordings (30 MB each). You '
            'may also add your name and email as contact details.\n'
            '• Location: your phone location, only when you allow it.\n'
            '• Consent: the date and time you agreed to these policies.',
      ),
      LegalSection(
        'Why We Use It',
        'To create and secure your account, receive and handle your '
            'reports, give you a Case ID, send updates about your '
            'reports, and help campus security respond to emergencies and '
            'SOS alerts. Report data is also used to spot trends and '
            'high-risk times and places on campus, so security can plan '
            'better. We do not use your data for advertising.',
      ),
      LegalSection(
        'Required and Optional',
        '• Required to make an account: name, email, phone number, and ID '
            '(students and staff).\n'
            '• Optional: profile photo, contact details in a report, evidence '
            'files and location.\n'
            'If you skip the optional items, some features may work less '
            'well.',
      ),
      LegalSection(
        'Your Location',
        'We ask for location access only "While Using the App". We do '
            'not track you all day. Your location is used when you send '
            'an SOS or make a report, and it keeps updating while an SOS '
            'is active.\n'
            'If you turn on Location Sharing, authorised staff can see '
            'your position on a live campus map while you use the app. '
            'With SOS auto-share on, your location is attached to your '
            'SOS automatically.\n'
            'You can turn these off any time in Profile & Settings or in '
            'your phone settings.',
      ),
      LegalSection(
        'Fingerprint and Phone Settings',
        'Fingerprint or face unlock is handled by your phone. SecuredU never '
            'sees or stores your fingerprint. Your choices for biometric '
            'login, location and notifications are saved on your phone.',
      ),
      LegalSection(
        'Who Can See It',
        '• Access is limited because reports can be sensitive. Only '
            'authorised security staff can open them: the Office of '
            'Security Management (OSEM) and IIUM Auxiliary Police, system '
            'administrators and, for residential colleges, Mahallah '
            'Management.\n'
            '• When you send an SOS, officers see your ID, your live '
            'location and the time.\n'
            '• Every SOS and every case update is saved in a log with the '
            "time and the officer's ID.\n"
            '• Our service providers process data for us: our cloud '
            'database and storage, Google Maps (to show locations), and '
            'Google if you sign in with Google. Google shares only your '
            'name and email, never your Google password.\n'
            '• We do not sell your data. We may share it with the '
            "authorities if the law requires it or to protect someone's "
            'safety.',
      ),
      LegalSection(
        'Storage and Security',
        'Your data is kept on secure cloud servers, which may be '
            'outside Malaysia. Data travels over encrypted connections '
            '(HTTPS), passwords are stored in hashed form, and role-based '
            'access control limits who can open reports. Files you upload '
            'are kept in private storage. If a serious data leak happens, '
            'we will tell you and the authorities as the law requires.',
      ),
      LegalSection(
        'How Long We Keep It',
        '• Account details: kept while your account is active, and '
            'deleted within $kDeletionDays days after you ask us to '
            'delete it.\n'
            '• Reports and evidence: resolved cases are archived, not '
            'deleted, because they are needed for safety records and '
            'trend analysis, unless the law requires otherwise.\n'
            '• When you delete your account: your login, profile details '
            'and photo are deleted. Reports you already sent are kept '
            'without your name or contact details, so the cases can be '
            'completed.',
      ),
      LegalSection(
        'Your Rights',
        'You can ask to see, correct or delete your data, limit how '
            'we use it, or withdraw your consent. You can edit your name '
            'and phone number in Profile & Settings. For other requests, '
            'email $kSupportEmail and we will reply within 21 days.\n'
            'You cannot delete a report after you submit it, and resolved '
            'cases are archived. Withdrawing consent may mean we cannot '
            'keep your account.',
      ),
      LegalSection(
        'Complaints and Changes',
        'We may update this policy and will tell you in the app. If you are '
            'unhappy with how we handle your data, contact us first, or '
            'complain to the Personal Data Protection Commissioner of '
            'Malaysia (Jabatan Perlindungan Data Peribadi, JPDP).',
      ),
    ],
  );

  static const _termsEn = LegalDoc(
    'Terms of Service',
    'These are the simple rules for using SecuredU. By signing up, you agree '
        'to them.',
    [
      LegalSection(
        'Who Can Use SecuredU',
        'Students, staff and visitors (public) of the campus. Students and '
            'staff sign up with their IIUM details. Public users can use any '
            'valid email or Google.',
      ),
      LegalSection(
        'Emergencies',
        'Emergency features are available only within the IIUM campus area and '
            'are handled by the IIUM Office of Security Management, International '
            'Islamic University Malaysia (IIUM).',
      ),
      LegalSection(
        'Your Account',
        'Give true information and keep your password safe. If you turn on '
            'biometric login, anyone whose fingerprint is saved on your phone '
            'can open SecuredU. Tell us at once if someone else uses your '
            'account.',
      ),
      LegalSection(
        'Making a Report',
        'Use SecuredU only for real safety concerns such as sexual '
            'harassment, bullying, theft or safety threats. Each report '
            'needs a category, description, date and time. Report only '
            'what you truly saw or experienced and give accurate details. '
            'Do not send false, abusive or joke reports.',
      ),
      LegalSection(
        'Evidence You Upload',
        'You can add up to 5 photos, files or audio recordings, 30 MB each. '
            'Upload only what you are allowed to share. Do not upload illegal '
            "content, or other people's private details unless the report "
            'needs them. You own your files, and you allow us to store and '
            'use them to handle your report.',
      ),
      LegalSection(
        'Your Case ID and Reports',
        'Each report gets a Case ID so you can track it. Keep it safe '
            'and do not share it publicly. You cannot delete a report '
            'after you submit it, and resolved cases are archived, not '
            'deleted. If something needs correcting, contact us.',
      ),
      LegalSection(
        'SOS and Location',
        'SOS needs internet, location permission and a working phone. '
            'Your location is attached to the SOS whenever your phone can '
            'provide it, and it keeps updating while the SOS is active. '
            'Once sent, an SOS cannot be fully cancelled, and every SOS '
            'is saved in a log. Delays or failures can happen, so we '
            'cannot promise help will always arrive. Do not trigger SOS '
            'as a test or a prank.',
      ),
      LegalSection(
        'Misuse and Our Rights',
        'If you break these terms, we may review, suspend or remove your '
            'account or content, and the university may take action under '
            'its rules or the law.',
      ),
      LegalSection(
        'Limits',
        'We try to keep SecuredU working, but we cannot promise it will always '
            'be available or free of errors. As far as the law allows, we are '
            'not responsible for loss caused by outages, delays or things '
            'outside our control.',
      ),
      LegalSection(
        'Changes and Law',
        'We may update these terms. If you keep using the app after a '
            'change, you accept it. These terms follow the laws of Malaysia.',
      ),
    ],
  );

  static const _aboutEn = LegalDoc(
    'About SecuredU',
    'Stay Alert, Stay Safe. SecuredU is a campus safety app that helps you '
        'speak up and get help quickly.',
    numbered: false,
    [
      LegalSection(
        'What You Can Do',
        '• Report an incident with details, photos, files or audio.\n'
            '• Get a Case ID to track your report.\n'
            '• Send an SOS and share your location with the authorities.\n'
            '• Manage your profile, notifications and privacy settings.',
      ),
      LegalSection(
        'Who It Is For',
        'Students, staff and the public who visit the campus.',
      ),
      LegalSection(
        'Your Privacy',
        'We only collect what we need and never sell your data. Read the '
            'Privacy Policy for details.',
      ),
      LegalSection('Version', '1.0.0'),
      LegalSection('Contact', kSupportEmail),
    ],
  );

  // ───────────────────────── Bahasa Melayu ─────────────────────────

  static const _privacyMs = LegalDoc(
    'Dasar Privasi',
    'Kami mengambil berat tentang privasi anda. Halaman ini menerangkan '
        'dengan ringkas maklumat yang dikumpul oleh SecuredU dan sebabnya. '
        'Dasar ini berpandukan Akta Perlindungan Data Peribadi 2010 (PDPA) '
        'Malaysia.',
    [
      LegalSection(
        'Maklumat yang Kami Kumpul',
        '• Akaun: nama, e-mel, nombor telefon, gambar profil, jenis akaun, '
            'serta nombor matrik atau ID staf (pelajar dan staf sahaja).\n'
            '• Laporan: tajuk, kategori (Gangguan Seksual, Buli, Kecurian '
            'atau Ancaman Keselamatan), tempat di kampus, tarikh dan masa, '
            'penerangan, serta sehingga 5 foto, fail atau rakaman audio '
            '(30 MB setiap satu). Anda juga boleh menambah nama dan e-mel '
            'sebagai maklumat perhubungan.\n'
            '• Lokasi: lokasi telefon anda, hanya apabila anda '
            'membenarkannya.\n'
            '• Persetujuan: tarikh dan masa anda bersetuju dengan dasar ini.',
      ),
      LegalSection(
        'Mengapa Kami Menggunakannya',
        'Untuk membuat dan melindungi akaun anda, menerima dan '
            'menguruskan laporan anda, memberikan ID Kes kepada anda, '
            'menghantar makluman tentang laporan anda, serta membantu '
            'pihak keselamatan kampus bertindak semasa kecemasan dan '
            'amaran SOS. Data laporan juga digunakan untuk mengenal pasti '
            'trend serta masa dan tempat berisiko tinggi di kampus supaya '
            'pihak keselamatan dapat merancang dengan lebih baik. Kami '
            'tidak menggunakan data anda untuk tujuan pengiklanan.',
      ),
      LegalSection(
        'Maklumat Wajib dan Pilihan',
        '• Wajib untuk membuat akaun: nama, e-mel, nombor telefon dan ID '
            '(pelajar dan staf).\n'
            '• Pilihan: gambar profil, maklumat perhubungan dalam laporan, '
            'fail bukti dan lokasi.\n'
            'Jika anda tidak memberikan maklumat pilihan, sesetengah ciri '
            'mungkin tidak berfungsi dengan baik.',
      ),
      LegalSection(
        'Lokasi Anda',
        'Kami meminta akses lokasi hanya "Semasa Aplikasi Digunakan". '
            'Kami tidak menjejaki anda sepanjang hari. Lokasi anda '
            'digunakan apabila anda menghantar SOS atau membuat laporan, '
            'dan dikemas kini secara berterusan semasa SOS aktif.\n'
            'Jika anda menghidupkan Perkongsian Lokasi, kakitangan yang '
            'diberi kuasa boleh melihat kedudukan anda pada peta kampus '
            'secara langsung semasa anda menggunakan aplikasi. Jika '
            'perkongsian lokasi automatik semasa SOS dihidupkan, lokasi '
            'anda dilampirkan pada SOS secara automatik.\n'
            'Anda boleh mematikan semua ini pada bila-bila masa di Profil '
            '& Tetapan atau dalam tetapan telefon anda.',
      ),
      LegalSection(
        'Cap Jari dan Tetapan Telefon',
        'Cap jari atau buka kunci muka diuruskan oleh telefon anda. '
            'SecuredU tidak pernah melihat atau menyimpan cap jari anda. '
            'Pilihan anda untuk log masuk biometrik, lokasi dan '
            'pemberitahuan disimpan dalam telefon anda.',
      ),
      LegalSection(
        'Siapa yang Boleh Melihatnya',
        '• Akses dihadkan kerana laporan mungkin bersifat sensitif. '
            'Hanya kakitangan keselamatan yang diberi kuasa boleh '
            'membukanya: Office of Security Management (OSEM) dan Polis '
            'Bantuan IIUM, pentadbir sistem dan, bagi kolej kediaman, '
            'Pengurusan Mahallah.\n'
            '• Apabila anda menghantar SOS, pegawai dapat melihat ID '
            'anda, lokasi langsung anda dan masanya.\n'
            '• Setiap SOS dan setiap kemas kini kes direkodkan dalam log '
            'bersama masa dan ID pegawai terbabit.\n'
            '• Penyedia perkhidmatan kami memproses data bagi pihak kami: '
            'pangkalan data dan storan awan kami, Google Maps (untuk '
            'memaparkan lokasi), serta Google jika anda log masuk dengan '
            'Google. Google hanya berkongsi nama dan e-mel anda, dan '
            'tidak pernah berkongsi kata laluan Google anda.\n'
            '• Kami tidak menjual data anda. Kami boleh berkongsi data '
            'dengan pihak berkuasa jika dikehendaki oleh undang-undang '
            'atau untuk melindungi keselamatan seseorang.',
      ),
      LegalSection(
        'Penyimpanan dan Keselamatan',
        'Data anda disimpan di pelayan awan yang selamat, yang '
            'mungkin terletak di luar Malaysia. Data dihantar melalui '
            'sambungan yang disulitkan (HTTPS), kata laluan disimpan '
            'dalam bentuk cincang (hash), dan kawalan akses berasaskan '
            'peranan menghadkan siapa yang boleh membuka laporan. Fail '
            'yang anda muat naik disimpan dalam storan persendirian. Jika '
            'berlaku kebocoran data yang serius, kami akan memaklumkan '
            'anda dan pihak berkuasa seperti yang dikehendaki oleh '
            'undang-undang.',
      ),
      LegalSection(
        'Tempoh Kami Menyimpan Data',
        '• Butiran akaun: disimpan selagi akaun anda aktif, dan '
            'dipadam dalam tempoh $kDeletionDays hari selepas anda '
            'meminta kami memadamnya.\n'
            '• Laporan dan bukti: kes yang telah selesai diarkibkan dan '
            'tidak dipadam, kerana diperlukan untuk rekod keselamatan dan '
            'analisis trend, kecuali undang-undang menghendaki '
            'sebaliknya.\n'
            '• Apabila anda memadam akaun: log masuk, butiran profil dan '
            'gambar anda dipadam. Laporan yang telah anda hantar disimpan '
            'tanpa nama atau maklumat perhubungan anda supaya kes '
            'tersebut dapat diselesaikan.',
      ),
      LegalSection(
        'Hak Anda',
        'Anda berhak meminta akses kepada data anda, membetulkan atau '
            'memadamnya, menghadkan penggunaannya, atau menarik balik '
            'persetujuan anda. Anda boleh mengedit nama dan nombor '
            'telefon anda di Profil & Tetapan. Untuk permintaan lain, '
            'hantar e-mel kepada $kSupportEmail dan kami akan membalas '
            'dalam tempoh 21 hari.\n'
            'Anda tidak boleh memadam laporan selepas menghantarnya, dan '
            'kes yang telah selesai diarkibkan. Penarikan balik '
            'persetujuan mungkin menyebabkan kami tidak dapat mengekalkan '
            'akaun anda.',
      ),
      LegalSection(
        'Aduan dan Perubahan',
        'Kami mungkin mengemas kini dasar ini dan akan memaklumkan anda '
            'dalam aplikasi. Jika anda tidak berpuas hati dengan cara kami '
            'mengendalikan data anda, sila hubungi kami terlebih dahulu, '
            'atau mengadu kepada Pesuruhjaya Perlindungan Data Peribadi '
            'Malaysia (Jabatan Perlindungan Data Peribadi, JPDP).',
      ),
    ],
  );

  static const _termsMs = LegalDoc(
    'Syarat Perkhidmatan',
    'Berikut ialah peraturan mudah untuk menggunakan SecuredU. Dengan '
        'mendaftar, anda bersetuju dengannya.',
    [
      LegalSection(
        'Siapa yang Boleh Menggunakan SecuredU',
        'Pelajar, kakitangan dan pengunjung (orang awam) kampus. Pelajar '
            'dan staf mendaftar dengan butiran IIUM mereka. Pengguna awam '
            'boleh menggunakan mana-mana e-mel yang sah atau Google.',
      ),
      LegalSection(
        'Kecemasan',
        'Ciri kecemasan hanya tersedia dalam kawasan kampus UIAM dan '
            'dikendalikan oleh Pejabat Pengurusan Keselamatan UIAM, Universiti '
            'Islam Antarabangsa Malaysia (UIAM).',
      ),
      LegalSection(
        'Akaun Anda',
        'Berikan maklumat yang benar dan jaga kata laluan anda dengan baik. '
            'Jika anda menghidupkan log masuk biometrik, sesiapa sahaja yang '
            'cap jarinya disimpan dalam telefon anda boleh membuka '
            'SecuredU. Maklumkan kepada kami dengan segera jika orang lain '
            'menggunakan akaun anda.',
      ),
      LegalSection(
        'Membuat Laporan',
        'Gunakan SecuredU hanya untuk isu keselamatan yang '
            'benar-benar berlaku, seperti gangguan seksual, buli, '
            'kecurian atau ancaman keselamatan. Setiap laporan memerlukan '
            'kategori, penerangan, tarikh dan masa. Laporkan hanya '
            'perkara yang anda lihat atau alami sendiri dan berikan '
            'butiran yang tepat. Jangan menghantar laporan palsu, kesat '
            'atau main-main.',
      ),
      LegalSection(
        'Bukti yang Anda Muat Naik',
        'Anda boleh menambah sehingga 5 foto, fail atau rakaman audio, '
            'setiap satu sehingga 30 MB. Muat naik hanya bahan yang anda '
            'berhak kongsi. Jangan memuat naik kandungan yang menyalahi '
            'undang-undang, atau butiran peribadi orang lain kecuali '
            'laporan itu memerlukannya. Fail tersebut kekal milik anda, dan '
            'anda membenarkan kami menyimpan serta menggunakannya untuk '
            'menguruskan laporan anda.',
      ),
      LegalSection(
        'ID Kes dan Laporan Anda',
        'Setiap laporan akan diberikan ID Kes supaya anda dapat '
            'menjejaki laporan tersebut. Simpan ID Kes dengan selamat dan '
            'jangan dikongsi secara terbuka. Anda tidak boleh memadam '
            'laporan selepas menghantarnya, dan kes yang telah selesai '
            'diarkibkan, bukan dipadam. Jika sesuatu perlu dibetulkan, '
            'hubungi kami.',
      ),
      LegalSection(
        'SOS dan Lokasi',
        'SOS memerlukan sambungan internet, kebenaran akses lokasi '
            'dan telefon yang berfungsi. Lokasi anda dilampirkan pada SOS '
            'apabila telefon anda dapat menyediakannya, dan dikemas kini '
            'secara berterusan semasa SOS aktif. Setelah dihantar, SOS '
            'tidak boleh dibatalkan sepenuhnya, dan setiap SOS direkodkan '
            'dalam log. Kelewatan atau kegagalan mungkin berlaku, jadi '
            'kami tidak dapat menjamin bantuan akan sentiasa sampai. '
            'Jangan mencetuskan SOS sebagai ujian atau gurauan.',
      ),
      LegalSection(
        'Salah Guna dan Hak Kami',
        'Jika anda melanggar syarat ini, kami boleh menyemak, menggantung '
            'atau membuang akaun atau kandungan anda, dan pihak universiti '
            'boleh mengambil tindakan di bawah peraturannya atau '
            'undang-undang.',
      ),
      LegalSection(
        'Had Tanggungjawab',
        'Kami berusaha memastikan SecuredU sentiasa berfungsi, tetapi '
            'tidak dapat menjamin bahawa ia sentiasa tersedia atau bebas '
            'daripada ralat. Setakat yang dibenarkan oleh undang-undang, '
            'kami tidak bertanggungjawab atas kerugian yang disebabkan oleh '
            'gangguan, kelewatan atau perkara di luar kawalan kami.',
      ),
      LegalSection(
        'Perubahan dan Undang-Undang',
        'Kami mungkin mengemas kini syarat ini. Jika anda terus '
            'menggunakan aplikasi selepas perubahan dibuat, anda dianggap '
            'menerima syarat yang baharu. Syarat ini tertakluk kepada '
            'undang-undang Malaysia.',
      ),
    ],
  );

  static const _aboutMs = LegalDoc(
    'Tentang SecuredU',
    'Sentiasa Peka, Sentiasa Selamat. SecuredU ialah aplikasi keselamatan '
        'kampus yang membantu anda bersuara dan mendapatkan bantuan dengan '
        'cepat.',
    numbered: false,
    [
      LegalSection(
        'Apa yang Boleh Anda Lakukan',
        '• Melaporkan kejadian dengan butiran, foto, fail atau audio.\n'
            '• Mendapatkan ID Kes untuk menjejaki laporan anda.\n'
            '• Menghantar SOS dan berkongsi lokasi anda dengan pihak '
            'berkuasa.\n'
            '• Menguruskan profil, pemberitahuan dan tetapan privasi anda.',
      ),
      LegalSection(
        'Untuk Siapa',
        'Pelajar, kakitangan dan orang awam yang mengunjungi kampus.',
      ),
      LegalSection(
        'Privasi Anda',
        'Kami hanya mengumpul maklumat yang diperlukan dan tidak pernah '
            'menjual data anda. Baca Dasar Privasi untuk maklumat lanjut.',
      ),
      LegalSection('Versi', '1.0.0'),
      LegalSection('Hubungi Kami', kSupportEmail),
    ],
  );
}
