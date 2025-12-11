import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import '../models/product.dart';
import '../services/product_service.dart';

class ProductViewModel extends ChangeNotifier {
  final ProductService _productService = ProductService();

  List<Product> _products = []; // Productos de la API
  List<Product> _localProducts = []; // Productos creados localmente
  List<String> _categories = [];
  Product? _selectedProduct;
  bool _isLoading = false;
  String? _error;
  String? _selectedCategory;
  int _nextLocalId = 1000; // IDs para productos locales empiezan en 1000

  ProductViewModel() {
    _loadLocalProducts();
  }

  // Cargar productos locales guardados
  Future<void> _loadLocalProducts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final productsJson = prefs.getString('local_products');
      
      if (productsJson != null) {
        final List<dynamic> decoded = json.decode(productsJson);
        _localProducts = decoded.map((json) => Product.fromJson(json)).toList();
        
        // Actualizar el contador de IDs
        if (_localProducts.isNotEmpty) {
          final maxId = _localProducts.map((p) => p.id ?? 0).reduce((a, b) => a > b ? a : b);
          _nextLocalId = maxId + 1;
        }
        
        notifyListeners();
      }
    } catch (e) {
      // Error al cargar, continuar con lista vacía
    }
  }

  // Guardar productos locales
  Future<void> _saveLocalProducts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final productsJson = json.encode(
        _localProducts.map((p) => p.toJson()).toList(),
      );
      await prefs.setString('local_products', productsJson);
    } catch (e) {
      // Error al guardar
    }
  }

  // Getters
  List<Product> get products {
    // Mostrar primero los locales, luego los de la API
    return [..._localProducts, ..._products];
  }
  List<String> get categories => _categories;
  Product? get selectedProduct => _selectedProduct;
  bool get isLoading => _isLoading;
  String? get error => _error;
  String? get selectedCategory => _selectedCategory;

  // Fetch all products
  Future<void> fetchProducts() async {
    _setLoading(true);
    _error = null;

    try {
      final apiProducts = await _productService.getAllProducts();
      _products = apiProducts;
      notifyListeners();
    } catch (e) {
      // Si no hay internet, solo mostramos productos locales (si hay)
      if (_localProducts.isNotEmpty) {
        _error = 'Sin conexión a internet. Mostrando solo productos locales.';
      } else {
        _error = e.toString();
      }
      notifyListeners();
    } finally {
      _setLoading(false);
    }
  }

  // Fetch product by ID
  Future<void> fetchProductById(int id) async {
    _setLoading(true);
    _error = null;

    try {
      _selectedProduct = await _productService.getProductById(id);
      notifyListeners();
    } catch (e) {
      _error = e.toString();
      notifyListeners();
    } finally {
      _setLoading(false);
    }
  }

  // Fetch categories
  Future<void> fetchCategories() async {
    try {
      _categories = await _productService.getAllCategories();
      notifyListeners();
    } catch (e) {
      _error = e.toString();
      notifyListeners();
    }
  }

  // Fetch products by category
  Future<void> fetchProductsByCategory(String category) async {
    _setLoading(true);
    _error = null;
    _selectedCategory = category;

    try {
      _products = await _productService.getProductsByCategory(category);
      notifyListeners();
    } catch (e) {
      _error = e.toString();
      notifyListeners();
    } finally {
      _setLoading(false);
    }
  }

  // Clear category filter
  void clearCategoryFilter() {
    _selectedCategory = null;
    fetchProducts();
  }

  // Create product (100% LOCAL)
  Future<bool> createProduct(Product product) async {
    _setLoading(true);
    _error = null;

    try {
      // Guardar localmente con ID único (sin llamar a la API)
      final localProduct = product.copyWith(id: _nextLocalId++);
      _localProducts.insert(0, localProduct);
      await _saveLocalProducts();
      notifyListeners();
      return true;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return false;
    } finally {
      _setLoading(false);
    }
  }

  // Update product (100% LOCAL)
  Future<bool> updateProduct(int id, Product product) async {
    _setLoading(true);
    _error = null;

    try {
      // Buscar en productos locales
      final localIndex = _localProducts.indexWhere((p) => p.id == id);
      if (localIndex != -1) {
        // Actualizar producto local
        _localProducts[localIndex] = product.copyWith(id: id);
      } else {
        // Si es de la API, moverlo a locales para mantener cambios
        final apiIndex = _products.indexWhere((p) => p.id == id);
        if (apiIndex != -1) {
          _products.removeAt(apiIndex);
          _localProducts.insert(0, product.copyWith(id: id));
        }
      }
      await _saveLocalProducts();
      notifyListeners();
      return true;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return false;
    } finally {
      _setLoading(false);
    }
  }

  // Delete product (100% LOCAL)
  Future<bool> deleteProduct(int id) async {
    _setLoading(true);
    _error = null;

    try {
      // Eliminar de locales o de API (sin llamar a la API)
      _localProducts.removeWhere((product) => product.id == id);
      _products.removeWhere((product) => product.id == id);
      await _saveLocalProducts();
      notifyListeners();
      return true;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return false;
    } finally {
      _setLoading(false);
    }
  }

  // Set selected product
  void setSelectedProduct(Product? product) {
    _selectedProduct = product;
    notifyListeners();
  }

  // Helper method to set loading state
  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  // Clear error
  void clearError() {
    _error = null;
    notifyListeners();
  }
}
