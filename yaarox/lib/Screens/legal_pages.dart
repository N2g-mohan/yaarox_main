import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:yaarox_app/theme/app_colors.dart';
import 'package:http/http.dart' as http;
import 'package:webview_flutter/webview_flutter.dart';

import '../Api_services/api_config.dart';

enum LegalDocument { privacy, terms, community }

extension LegalDocumentDetails on LegalDocument {
  String get apiKey => switch (this) {
    LegalDocument.privacy => 'privacy',
    LegalDocument.terms => 'terms',
    LegalDocument.community => 'community',
  };

  String get title => switch (this) {
    LegalDocument.privacy => 'Privacy policy',
    LegalDocument.terms => 'Terms & conditions',
    LegalDocument.community => 'Community guidelines',
  };
}

class LegalLinks {
  static Future<Uri> getUri(LegalDocument document) async {
    final endpoint = Uri.parse('$baseUrl/legal-links');
    final response = await http
        .get(endpoint)
        .timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw StateError('Unable to load legal links (${response.statusCode}).');
    }

    final payload = jsonDecode(response.body);
    if (payload is! Map<String, dynamic> ||
        payload['links'] is! Map<String, dynamic>) {
      throw const FormatException('The legal links response is invalid.');
    }

    final rawUri = payload['links'][document.apiKey];
    if (rawUri is! String) {
      throw const FormatException('The requested legal link is unavailable.');
    }

    final uri = Uri.tryParse(rawUri);
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host != 'n2g-mohan.github.io') {
      throw const FormatException('The requested legal link is invalid.');
    }
    return uri;
  }
}

class LegalPage extends StatefulWidget {
  const LegalPage({super.key, required this.document});

  final LegalDocument document;

  @override
  State<LegalPage> createState() => _LegalPageState();
}

class _LegalPageState extends State<LegalPage> {
  WebViewController? _controller;
  bool _isLoading = true;
  bool _canGoBack = false;
  int _progress = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadLegalPage();
  }

  Future<void> _loadLegalPage() async {
    setState(() {
      _isLoading = true;
      _progress = 0;
      _error = null;
      _canGoBack = false;
      _controller = null;
    });

    try {
      final uri = await LegalLinks.getUri(widget.document);
      if (!mounted) return;

      final controller = WebViewController();
      await controller.setJavaScriptMode(JavaScriptMode.unrestricted);
      await controller.setNavigationDelegate(
        NavigationDelegate(
          onProgress: (progress) {
            if (!mounted) return;
            setState(() => _progress = progress);
          },
          onPageStarted: (_) {
            if (!mounted) return;
            setState(() {
              _isLoading = true;
              _error = null;
            });
          },
          onPageFinished: (_) {
            if (!mounted) return;
            setState(() => _isLoading = false);
            _updateCanGoBack(controller);
          },
          onWebResourceError: (error) {
            if (error.isForMainFrame != true || !mounted) return;
            setState(() {
              _isLoading = false;
              _error = error.description;
            });
          },
        ),
      );
      setState(() => _controller = controller);
      await controller.loadRequest(uri);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = 'Unable to open this page. $error';
      });
    }
  }

  Future<void> _updateCanGoBack(WebViewController controller) async {
    final canGoBack = await controller.canGoBack();
    if (!mounted) return;
    setState(() => _canGoBack = canGoBack);
  }

  Future<void> _handleBack() async {
    final controller = _controller;
    if (controller != null && await controller.canGoBack()) {
      await controller.goBack();
      await _updateCanGoBack(controller);
      return;
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<void>(
      canPop: !_canGoBack,
      onPopInvokedWithResult: (didPop, _) async {
        if (!didPop) await _handleBack();
      },
      child: Scaffold(
        backgroundColor: AppColors.charcoalBackground,
        appBar: AppBar(
          backgroundColor: AppColors.charcoalSurface,
          foregroundColor: AppColors.charcoalTextPrimary,
          title: Text(widget.document.title),
        ),
        body: Stack(
          children: [
            if (_controller case final controller?)
              WebViewWidget(controller: controller),
            if (_isLoading)
              Align(
                alignment: Alignment.topCenter,
                child: LinearProgressIndicator(
                  value: _progress == 0 ? null : _progress / 100,
                  color: AppColors.charcoalGold,
                  backgroundColor: AppColors.charcoalSurfaceSoft,
                ),
              ),
            if (_error case final error?)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        error,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppColors.charcoalTextPrimary,
                        ),
                      ),
                      const SizedBox(height: 16),
                      OutlinedButton(
                        onPressed: _loadLegalPage,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
