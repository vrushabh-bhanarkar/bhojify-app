class OfferModel {
  final int id;
  final String name;
  final double discountPercent;

  OfferModel({
    required this.id,
    required this.name,
    required this.discountPercent,
  });

  factory OfferModel.fromJson(Map<String, dynamic> json) {
    return OfferModel(
      id: json['id'] ?? 0,
      name: json['name'] ?? '',
      discountPercent: (json['discount_percent'] ?? 0).toDouble(),
    );
  }
}
