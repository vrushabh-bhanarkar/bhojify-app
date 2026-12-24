class OfferModel {
  final int id;
  final String name;
  final double discountPercent;
  final String? what;
  final String? when;
  final String? state;
  final bool autoApply;

  OfferModel({
    required this.id,
    required this.name,
    required this.discountPercent,
    this.what,
    this.when,
    this.state,
    this.autoApply = true,
  });

  bool get isLive => state == null || state!.toLowerCase() == 'live';

  factory OfferModel.fromJson(Map<String, dynamic> json) {
    return OfferModel(
      id: json['id'] ?? 0,
      name: json['name'] ?? '',
      discountPercent: (json['discount_percent'] ?? 0).toDouble(),
      what: json['what']?.toString(),
      when: json['when']?.toString(),
      state: json['state']?.toString(),
      autoApply: json['auto_apply'] == null ? true : json['auto_apply'] == true,
    );
  }
}
