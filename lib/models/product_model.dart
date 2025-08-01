class Product {
  final int id;
  final String name;
  final double price;
  final int stock;

  Product({
    required this.id,
    required this.name,
    required this.price,
    required this.stock,
  });

  factory Product.fromJson(Map<String, dynamic> json) {
    return Product(
      id: int.tryParse(json['Id'].toString()) ?? 0,
      name: json['ProductName'] ?? '',
      price: double.tryParse(json['Price'].toString()) ?? 0.0,
      stock: int.tryParse(json['Stock'].toString()) ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {'Id': id, 'ProductName': name, 'Price': price, 'Stock': stock};
  }
}
