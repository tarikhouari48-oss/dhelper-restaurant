import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../models/order_model.dart';

class TicketService {
  static const _rollFormat = PdfPageFormat(
    80 * PdfPageFormat.mm,
    double.infinity,
    marginAll: 4 * PdfPageFormat.mm,
  );

  Future<void> printOrderTickets(RestaurantOrder order) async {
    final doc = pw.Document();
    doc.addPage(_buildPage(order, 'COCINA'));
    doc.addPage(_buildPage(order, 'REPARTO'));

    await Printing.layoutPdf(
      onLayout: (_) => doc.save(),
      name: 'Pedido #${_shortId(order.id)}',
    );
  }

  pw.Page _buildPage(RestaurantOrder order, String label) {
    final now     = DateTime.now();
    final date    = '${_p(now.day)}/${_p(now.month)}/${now.year}';
    final time    = '${_p(now.hour)}:${_p(now.minute)}';
    final courier = pw.Font.courier();
    final courierB = pw.Font.courierBold();
    final shortId = _shortId(order.id);

    String eur(double v) => '${v.toStringAsFixed(2)} EUR';

    pw.TextStyle s(double size, {bool bold = false, double? spacing}) =>
        pw.TextStyle(
          font: bold ? courierB : courier,
          fontSize: size,
          letterSpacing: spacing,
        );

    pw.Widget dbl() => pw.Column(children: [
          pw.SizedBox(height: 1),
          pw.Divider(thickness: 1.5, color: PdfColors.black),
          pw.SizedBox(height: 1),
        ]);

    pw.Widget dash() => pw.Column(children: [
          pw.SizedBox(height: 1),
          pw.Text('- - - - - - - - - - - - - - - - - - - - - - - - - - -',
              style: s(7)),
          pw.SizedBox(height: 1),
        ]);

    pw.Widget thin() => pw.Column(children: [
          pw.SizedBox(height: 1),
          pw.Divider(thickness: 0.5, color: PdfColors.black),
          pw.SizedBox(height: 1),
        ]);

    pw.Widget row(String label, String value, {bool bold = false}) =>
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(label, style: s(9)),
            pw.Text(value, style: s(9, bold: bold)),
          ],
        );

    final paymentLabel = switch (order.paymentType) {
      PaymentType.cash  => 'Efectivo',
      PaymentType.card  => 'Tarjeta',
      PaymentType.bizum => 'Bizum',
    };

    return pw.Page(
      pageFormat: _rollFormat,
      build: (ctx) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [

          // ── HEADER ──────────────────────────────────
          pw.Center(
            child: pw.Text('D H E L P E R',
                style: s(18, bold: true, spacing: 3)),
          ),
          pw.Center(child: pw.Text('S M A R T   S E R V I C E S', style: s(8, spacing: 1))),
          pw.SizedBox(height: 3),
          pw.Center(child: pw.Text('Plus qu\'un service, une solution.', style: pw.TextStyle(font: courier, fontSize: 8, fontStyle: pw.FontStyle.italic))),
          pw.SizedBox(height: 4),
          dbl(),

          // ── ORDER INFO ───────────────────────────────
          pw.SizedBox(height: 3),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text('Commande : #$shortId', style: s(10, bold: true)),
              pw.Text(date, style: s(9)),
            ],
          ),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text('Type : LIVRAISON', style: s(9)),
              pw.Text(time, style: s(9)),
            ],
          ),
          if (order.fromAiCall) ...[
            pw.SizedBox(height: 2),
            pw.Text('★ Pedido via llamada AI', style: s(8)),
          ],
          pw.SizedBox(height: 4),
          dbl(),

          // ── CUSTOMER ─────────────────────────────────
          pw.SizedBox(height: 3),
          pw.Text('CLIENTE', style: s(8, bold: true, spacing: 1.5)),
          pw.SizedBox(height: 2),
          row('Nombre :', order.customerName, bold: true),
          row('Tel :', order.phoneNumber),
          row('Direccion :', ''),
          pw.Padding(
            padding: const pw.EdgeInsets.only(left: 8),
            child: pw.Text(order.deliveryAddress, style: s(9)),
          ),
          pw.SizedBox(height: 4),
          dbl(),

          // ── ITEMS ────────────────────────────────────
          pw.SizedBox(height: 3),
          pw.Row(children: [
            pw.SizedBox(width: 26, child: pw.Text('QTY', style: s(8, bold: true))),
            pw.Expanded(child: pw.Text('ARTICULO', style: s(8, bold: true))),
            pw.Text('TOTAL', style: s(8, bold: true)),
          ]),
          dash(),
          pw.SizedBox(height: 2),
          ...order.items.map((item) => pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 4),
            child: pw.Row(children: [
              pw.SizedBox(
                width: 26,
                child: pw.Text('${item.quantity}x', style: s(10, bold: true)),
              ),
              pw.Expanded(
                child: pw.Text(item.name, style: s(10)),
              ),
              pw.Text(
                eur(item.price * item.quantity),
                style: s(10, bold: true),
              ),
            ]),
          )),
          pw.SizedBox(height: 2),
          dbl(),

          // ── TOTALS ───────────────────────────────────
          pw.SizedBox(height: 3),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text('Subtotal', style: s(9)),
              pw.Text(eur(order.total), style: s(9)),
            ],
          ),
          pw.SizedBox(height: 2),
          thin(),
          pw.SizedBox(height: 3),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text('TOTAL', style: s(16, bold: true)),
              pw.Text(eur(order.total), style: s(16, bold: true)),
            ],
          ),
          pw.SizedBox(height: 3),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text('Pago :', style: s(9)),
              pw.Text(paymentLabel, style: s(9, bold: true)),
            ],
          ),
          pw.SizedBox(height: 6),
          dbl(),

          // ── COPY LABEL (COCINA / REPARTO) ────────────
          pw.SizedBox(height: 6),
          pw.Center(
            child: pw.Container(
              padding: const pw.EdgeInsets.symmetric(horizontal: 24, vertical: 7),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(width: 2),
              ),
              child: pw.Text(label, style: s(18, bold: true, spacing: 3)),
            ),
          ),
          pw.SizedBox(height: 10),

          // ── FOOTER ───────────────────────────────────
          dbl(),
          pw.SizedBox(height: 5),
          pw.Center(child: pw.Text('Gracias por su pedido', style: s(11, bold: true))),
          pw.SizedBox(height: 4),
          pw.Center(child: pw.Text('Instagram / TikTok : @dhelper', style: s(8))),
          pw.Center(child: pw.Text('support@dhelper.app', style: s(8))),
          pw.SizedBox(height: 4),
          dash(),
          pw.Center(child: pw.Text('P O W E R E D   B Y   D H E L P E R', style: s(7, spacing: 1))),
          pw.SizedBox(height: 12),
        ],
      ),
    );
  }

  String _shortId(String id) =>
      id.length >= 8 ? id.substring(0, 8).toUpperCase() : id.toUpperCase();

  String _p(int n) => n.toString().padLeft(2, '0');
}
