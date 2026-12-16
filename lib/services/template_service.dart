import 'package:flutter/material.dart';

import '../models/qr_models.dart';
import '../models/saas_models.dart';

/// Built-in QR templates, retail-first (the beachhead market for QRPress
/// SaaS), plus the cross-sell classics (Wi-Fi, business card, event pass).
///
/// Applying a template loads sample values into the Create form — the user
/// replaces them with their own product data.
abstract final class TemplateService {
  static const List<QrTemplate> templates = [
    QrTemplate(
      id: 'product-label',
      name: 'Product Label',
      description: 'Packaging & product QR → product page',
      icon: Icons.sell_outlined,
      category: 'Retail',
      contentType: QrContentType.url,
      fields: {'url': 'yourstore.example/products/denim-jacket-32'},
      caption: 'Denim Jacket · 32 · ₹1,499',
      foregroundColor: Color(0xFF000000),
      backgroundColor: Color(0xFFFFFFFF),
      errorLevel: QrErrorLevel.q,
    ),
    QrTemplate(
      id: 'shelf-tag',
      name: 'Shelf Price Tag',
      description: 'Shelf-edge QR → SKU / offer page',
      icon: Icons.price_change_outlined,
      category: 'Retail',
      contentType: QrContentType.url,
      fields: {'url': 'yourstore.example/sku/1042'},
      caption: 'SKU 1042 · ₹999',
      foregroundColor: Color(0xFF0B2C4A),
      backgroundColor: Color(0xFFFFF8E7),
      errorLevel: QrErrorLevel.q,
    ),
    QrTemplate(
      id: 'garment-tag',
      name: 'Garment Hang Tag',
      description: 'Apparel tag → size chart / story page',
      icon: Icons.checkroom_outlined,
      category: 'Retail',
      contentType: QrContentType.url,
      fields: {'url': 'yourbrand.example/collections/summer'},
      caption: 'New Season · Scan for looks',
      foregroundColor: Color(0xFF4C1D95),
      backgroundColor: Color(0xFFFFFFFF),
      errorLevel: QrErrorLevel.h,
      requiredTier: PlanTier.pro,
    ),
    QrTemplate(
      id: 'asset-tag',
      name: 'Asset Tag',
      description: 'Equipment register → asset detail page',
      icon: Icons.inventory_2_outlined,
      category: 'Operations',
      contentType: QrContentType.text,
      fields: {'text': 'ASSET-2026-0042 · Laptop Dock, Store #4'},
      caption: 'Asset 0042 · Kitchen Dock',
      foregroundColor: Color(0xFF000000),
      backgroundColor: Color(0xFFF3F4F6),
      errorLevel: QrErrorLevel.h,
      requiredTier: PlanTier.pro,
    ),
    QrTemplate(
      id: 'wifi-poster',
      name: 'Wi-Fi Poster',
      description: 'Guest Wi-Fi — connect by scanning',
      icon: Icons.wifi,
      category: 'In-store',
      contentType: QrContentType.wifi,
      fields: {
        'ssid': 'YourStore_Guest',
        'password': '',
        'hidden': 'false',
      },
      caption: 'Free Wi-Fi · No password needed',
      foregroundColor: Color(0xFF134E4A),
      backgroundColor: Color(0xFFE6F4EA),
      errorLevel: QrErrorLevel.m,
    ),
    QrTemplate(
      id: 'delivery-label',
      name: 'Delivery / Returns',
      description: 'Parcel label → tracking / returns page',
      icon: Icons.local_shipping_outlined,
      category: 'Operations',
      contentType: QrContentType.url,
      fields: {'url': 'yourstore.example/track/DLV-88410'},
      caption: 'Track · DLV-88410',
      foregroundColor: Color(0xFF000000),
      backgroundColor: Color(0xFFFFFFFF),
      errorLevel: QrErrorLevel.h,
      requiredTier: PlanTier.team,
    ),
    QrTemplate(
      id: 'business-card',
      name: 'Business Card',
      description: 'Contact card (vCard)',
      icon: Icons.contact_page_outlined,
      category: 'People',
      contentType: QrContentType.contact,
      fields: {
        'name': 'Your Name',
        'org': 'Your Business',
        'phone': '+91 98000 00000',
        'email': 'hello@yourbusiness.example',
        'website': 'yourbusiness.example',
      },
      caption: 'Save my contact',
      foregroundColor: Color(0xFF0B2C4A),
      backgroundColor: Color(0xFFE8F0FE),
      errorLevel: QrErrorLevel.m,
      requiredTier: PlanTier.pro,
    ),
    QrTemplate(
      id: 'event-pass',
      name: 'Event Pass',
      description: 'Entry pass / badge QR',
      icon: Icons.confirmation_number_outlined,
      category: 'Events',
      contentType: QrContentType.text,
      fields: {'text': 'PASS · Zone A · Row 12 · Seat 4'},
      caption: 'Entry Pass · Zone A',
      foregroundColor: Color(0xFF7F1D1D),
      backgroundColor: Color(0xFFFCE8E9),
      errorLevel: QrErrorLevel.q,
      requiredTier: PlanTier.team,
    ),
  ];

  static QrTemplate? byId(String id) {
    for (final t in templates) {
      if (t.id == id) return t;
    }
    return null;
  }
}
