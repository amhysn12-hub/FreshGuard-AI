typedef PostText = ({String product, String seller, String place});

class ShipmentPost {
  const ShipmentPost({
    required this.image,
    required this.ar,
    required this.en,
    required this.tons,
    required this.pricePerTon,
  });
  final String image;
  final PostText ar, en;
  final int tons, pricePerTon;

  static const samples = [
    ShipmentPost(
      image: 'assets/images/shipments/banana.png',
      ar: (
        product: 'موز — كافنديش',
        seller: 'شركة الوادي للتجارة الزراعية',
        place: 'الأغوار الشمالية، الأردن',
      ),
      en: (
        product: 'Cavendish bananas',
        seller: 'Al Wadi Agricultural Trading',
        place: 'Northern Jordan Valley, Jordan',
      ),
      tons: 20,
      pricePerTon: 650,
    ),
    ShipmentPost(
      image: 'assets/images/shipments/apple.png',
      ar: (
        product: 'تفاح — ريد ديليشس',
        seller: 'شركة البستان للتصدير',
        place: 'الشوبك، الأردن',
      ),
      en: (
        product: 'Red Delicious apples',
        seller: 'Al Bustan Exports',
        place: 'Shobak, Jordan',
      ),
      tons: 15,
      pricePerTon: 800,
    ),
  ];
}
