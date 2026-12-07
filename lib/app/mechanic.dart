/// The three core-mechanic candidates the prototype lets the player compare
/// (plan section 9.2, open decision 2).
enum Mechanic {
  turnBased(
    code: 'sira',
    badge: 'A',
    title: 'Sıra Tabanlı',
    summary: 'Tepsiden bir harf seç, bir sütuna bırak. Süre yok.',
    hint: 'Alttan bir harf seç, sonra bir sütuna dokun. Harfi sürükleyip de bırakabilirsin.',
  ),
  realtime(
    code: 'gercek',
    badge: 'B',
    title: 'Gerçek Zamanlı',
    summary: 'Harfler yukarıdan düşer; ineceği sütunu sen seçersin.',
    hint: 'Bir sütuna dokun: harf oraya kayar. Aşağı kaydır ya da ortadaki düğme: hemen bırak.',
  ),
  tapSelect(
    code: 'dokun',
    badge: 'C',
    title: 'Dokun-Seç',
    summary: 'Komşu harfleri seçerek kelimeyi sen kurarsın; kendiliğinden patlama yok.',
    hint: 'Komşu harflere sırayla dokun ya da parmağını üzerlerinden kaydır, sonra Gönder.',
  );

  const Mechanic({
    required this.code,
    required this.badge,
    required this.title,
    required this.summary,
    required this.hint,
  });

  /// Value of the `mod` URL parameter that opens this mechanic directly.
  final String code;

  /// Letter the plan uses for this option.
  final String badge;
  final String title;
  final String summary;
  final String hint;

  static Mechanic? byCode(String? code) {
    for (final mechanic in values) {
      if (mechanic.code == code) return mechanic;
    }
    return null;
  }
}
