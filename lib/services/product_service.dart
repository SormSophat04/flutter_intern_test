import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../models/product_model.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:io';
import 'package:open_file/open_file.dart';
import 'package:csv/csv.dart';

class ProductService with ChangeNotifier {
  List<Product> _products = [];
  bool _isLoading = false;
  String? _errorMessage;
  int _currentPage = 0;
  final int _limit = 20;
  bool _hasMore = true;

  List<Product> get products => _products;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  bool get hasMore => _hasMore;

  ProductService() {
    fetchProducts();
  }

  Future<void> fetchProducts({bool refresh = false}) async {
    if (_isLoading) return;

    if (refresh) {
      _products = [];
      _currentPage = 0;
      _hasMore = true;
    }

    _isLoading = true;
    notifyListeners();

    try {
      final response = await http.get(
        Uri.parse(
          'https://internship-api-mssql.onrender.com/api/products?limit=$_limit&skip=${_currentPage * _limit}',
        ),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        final List<Product> fetchedProducts = (data as List)
            .map((productJson) => Product.fromJson(productJson))
            .toList();

        if (fetchedProducts.length < _limit) {
          _hasMore = false;
        }

        _products.addAll(fetchedProducts);
        _currentPage++;
        _errorMessage = null;
      } else {
        _errorMessage =
            'Failed to load products. Status code: ${response.statusCode}';
      }
    } catch (e) {
      _errorMessage = 'An error occurred: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> addProduct(Product product) async {
    _isLoading = true;
    notifyListeners();
    try {
      final response = await http.post(
        Uri.parse('https://internship-api-mssql.onrender.com/api/products'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode(product.toJson()),
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        await fetchProducts(refresh: true);
        _errorMessage = null;
        return true;
      } else {
        _errorMessage =
            'Failed to add product. Status code: ${response.statusCode}';
        return false;
      }
    } catch (e) {
      _errorMessage = 'An error occurred: $e';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> updateProduct(Product product) async {
    _isLoading = true;
    notifyListeners();
    try {
      final response = await http.put(
        Uri.parse(
          'https://internship-api-mssql.onrender.com/api/products/${product.id}',
        ),
        headers: {'Content-Type': 'application/json'},
        body: json.encode(product.toJson()),
      );
      if (response.statusCode == 200) {
        await fetchProducts(refresh: true);
        _hasMore = true; // Reset hasMore after update
        notifyListeners();
        _errorMessage = null;
        return true;
      } else {
        _errorMessage =
            'Failed to update product. Status code: ${response.statusCode}';
        return false;
      }
    } catch (e) {
      _errorMessage = 'An error occurred: $e';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> deleteProduct(int id) async {
    _isLoading = true;
    notifyListeners();
    try {
      final response = await http.delete(
        Uri.parse('https://internship-api-mssql.onrender.com/api/products/$id'),
      );
      if (response.statusCode == 200) {
        _products.removeWhere((product) => product.id == id);
        await fetchProducts(refresh: true);
        _errorMessage = null;
        return true;
      } else {
        return false;
      }
    } catch (e) {
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void sortProducts(String sortBy) {
    if (sortBy == 'price') {
      _products.sort((a, b) => b.price.compareTo(a.price)); // high to low
    } else if (sortBy == 'stock') {
      _products.sort((a, b) => b.stock.compareTo(a.stock)); // high to low
    }
    notifyListeners();
  }

  // PDF Export
  Future<void> createAndSavePdf() async {
    PdfDocument document = PdfDocument();
    final PdfPage page = document.pages.add();

    final PdfGrid grid = PdfGrid();
    grid.columns.add(count: 4);
    grid.headers.add(1);

    PdfGridRow header = grid.headers[0];
    header.cells[0].value = 'Product Name';
    header.cells[1].value = 'Price';
    header.cells[2].value = 'Stock';
    header.cells[3].value = 'ID';

    header.style = PdfGridRowStyle(
      backgroundBrush: PdfBrushes.indigo,
      textBrush: PdfBrushes.white,
      font: PdfStandardFont(
        PdfFontFamily.helvetica,
        10,
        style: PdfFontStyle.bold,
      ),
    );

    for (var product in _products) {
      PdfGridRow row = grid.rows.add();
      row.cells[0].value = product.name;
      row.cells[1].value = '\$${product.price.toStringAsFixed(2)}';
      row.cells[2].value = product.stock.toString();
      row.cells[3].value = product.id.toString();
    }

    grid.style.cellPadding = PdfPaddings(left: 5, right: 3, top: 4, bottom: 5);
    grid.draw(page: page, bounds: const Rect.fromLTWH(0, 0, 0, 0));

    final List<int> bytes = await document.save();
    document.dispose();

    final Directory directory = await getApplicationDocumentsDirectory();
    final String path = directory.path;
    final File file = File('$path/products.pdf');
    await file.writeAsBytes(bytes);
    OpenFile.open(file.path);
  }

  // CSV Export
  Future<void> createAndSaveCsv() async {
    List<List<dynamic>> rows = [];
    rows.add(['ID', 'Name', 'Price', 'Stock']);
    for (var product in _products) {
      rows.add([product.id, product.name, product.price, product.stock]);
    }

    String csv = const ListToCsvConverter().convert(rows);
    final Directory directory = await getApplicationDocumentsDirectory();
    final String path = directory.path;
    final File file = File('$path/products.csv');
    await file.writeAsString(csv);
    OpenFile.open(file.path);
  }
}
