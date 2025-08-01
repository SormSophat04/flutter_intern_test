import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/product_service.dart';
import '../models/product_model.dart';
import 'add_product_page.dart';
import 'edit_product_page.dart';
import 'package:debounce_throttle/debounce_throttle.dart';

class ProductListPage extends StatefulWidget {
  const ProductListPage({super.key});

  @override
  _ProductListPageState createState() => _ProductListPageState();
}

class _ProductListPageState extends State<ProductListPage> {
  final TextEditingController _searchController = TextEditingController();
  late final Debouncer<String> _debouncer;
  String _searchQuery = '';
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _debouncer = Debouncer(const Duration(milliseconds: 500), initialValue: '');
    _debouncer.values.listen((query) {
      setState(() {
        _searchQuery = query.toLowerCase();
      });
    });

    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      final productService = Provider.of<ProductService>(
        context,
        listen: false,
      );
      if (productService.hasMore && !productService.isLoading) {
        productService.fetchProducts();
      }
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _refreshProducts(BuildContext context) async {
    await Provider.of<ProductService>(
      context,
      listen: false,
    ).fetchProducts(refresh: true);
  }

  void _showDeleteConfirmation(BuildContext context, Product product) {
    showDialog(
      context: context,
      builder: (BuildContext ctx) {
        return AlertDialog(
          title: const Text('Confirm Deletion'),
          content: Text('Are you sure you want to delete "${product.name}"?'),
          actions: <Widget>[
            TextButton(
              child: const Text('Cancel'),
              onPressed: () {
                Navigator.of(ctx).pop();
              },
            ),
            TextButton(
              child: const Text('Yes', style: TextStyle(color: Colors.red)),
              onPressed: () async {
                Navigator.of(ctx).pop();
                final success = await Provider.of<ProductService>(
                  context,
                  listen: false,
                ).deleteProduct(product.id);
                if (success) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('${product.name} deleted successfully.'),
                      backgroundColor: Colors.green,
                    ),
                  );
                  Provider.of<ProductService>(
                    context,
                    listen: false,
                  ).fetchProducts(refresh: true);
                }
              },
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Products'),
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'pdf') {
                Provider.of<ProductService>(
                  context,
                  listen: false,
                ).createAndSavePdf();
              } else if (value == 'csv') {
                Provider.of<ProductService>(
                  context,
                  listen: false,
                ).createAndSaveCsv();
              }
            },
            itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
              const PopupMenuItem<String>(
                value: 'pdf',
                child: Text('Export as PDF'),
              ),
              const PopupMenuItem<String>(
                value: 'csv',
                child: Text('Export as CSV'),
              ),
            ],
          ),
          PopupMenuButton<String>(
            onSelected: (value) {
              Provider.of<ProductService>(
                context,
                listen: false,
              ).sortProducts(value);
            },
            icon: const Icon(Icons.sort),
            itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
              const PopupMenuItem<String>(
                value: 'price',
                child: Text('Sort by Price'),
              ),
              const PopupMenuItem<String>(
                value: 'stock',
                child: Text('Sort by Stock'),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: TextField(
              controller: _searchController,
              onChanged: (value) {
                _debouncer.value = value;
              },
              decoration: InputDecoration(
                labelText: 'Search by name',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8.0),
                ),
              ),
            ),
          ),
          Expanded(
            child: Consumer<ProductService>(
              builder: (context, productService, child) {
                if (productService.isLoading &&
                    productService.products.isEmpty) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (productService.errorMessage != null &&
                    productService.products.isEmpty) {
                  return Center(child: Text(productService.errorMessage!));
                }

                final filteredProducts = productService.products
                    .where((p) => p.name.toLowerCase().contains(_searchQuery))
                    .toList();

                if (filteredProducts.isEmpty &&
                    productService.products.isNotEmpty) {
                  return const Center(child: Text('No products found.'));
                }

                return RefreshIndicator(
                  onRefresh: () => _refreshProducts(context),
                  child: ListView.builder(
                    controller: _scrollController,
                    itemCount:
                        filteredProducts.length +
                        (productService.hasMore ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == filteredProducts.length) {
                        return const Padding(
                          padding: EdgeInsets.symmetric(vertical: 16.0),
                          child: Center(child: CircularProgressIndicator()),
                        );
                      }
                      final product = filteredProducts[index];
                      return Card(
                        color: Colors.white,
                        margin: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        child: ListTile(
                          title: Text(
                            product.name,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text(
                            'Price: \$${product.price.toStringAsFixed(2)} - Stock: ${product.stock}',
                          ),
                          trailing: SizedBox(
                            width: 100,
                            child: Row(
                              children: [
                                IconButton(
                                  icon: const Icon(
                                    Icons.edit,
                                    color: Colors.indigo,
                                  ),
                                  onPressed: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) =>
                                          EditProductPage(product: product),
                                    ),
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(
                                    Icons.delete,
                                    color: Colors.red,
                                  ),
                                  onPressed: () =>
                                      _showDeleteConfirmation(context, product),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: Colors.indigo,
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const AddProductPage()),
          );
        },
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }
}
