import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../models/order_model.dart';

class TicketService {
  static const _rollFormat = PdfPageFormat(
    80 * PdfPageFormat.mm,
    double.infinity,
    marginAll: 5 * PdfPageFormat.mm,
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
    final now = DateTime.now();
    final date =
        '${_p(now.day)}/${_p(now.month)}/${now.year}  ${_p(now.hour)}:${_p(now.minute)}';

    return pw.Page(
      pageFormat: _rollFormat,
      build: (context) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Center(
            child: pw.Text('D-helper',
                style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold)),
          ),
          pw.Center(child: pw.Text('TICKET DE PEDIDO', style: const pw.TextStyle(fontSize: 11))),
          pw.SizedBox(height: 6),
          pw.Divider(thickness: 1),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text('#${_shortId(order.id)}',
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12)),
              pw.Text(date, style: const pw.TextStyle(fontSize: 9)),
            ],
          ),
          pw.SizedBox(height: 6),
          pw.Text('Cliente: ${order.customerName}',
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
          pw.Text('Tel: ${order.phoneNumber}', style: const pw.TextStyle(fontSize: 10)),
          pw.Text('Dir: ${order.deliveryAddress}', style: const pw.TextStyle(fontSize: 10)),
          if (order.fromAiCall)
            pw.Text('* Pedido por llamada AI',
                style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600)),
          pw.Divider(),
          ...order.items.map(
            (item) => pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 3),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Expanded(
                    child: pw.Text('${item.quantity}x ${item.name}',
                        style: const pw.TextStyle(fontSize: 11)),
                  ),
                  pw.Text(
                    '${(item.price * item.quantity).toStringAsFixed(2)}€',
                    style: const pw.TextStyle(fontSize: 11),
                  ),
                ],
              ),
            ),
          ),
          pw.Divider(),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text('TOTAL',
                  style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
              pw.Text('${order.total.toStringAsFixed(2)}€',
                  style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
            ],
          ),
          pw.SizedBox(height: 12),
          pw.Center(
            child: pw.Container(
              padding: const pw.EdgeInsets.symmetric(horizontal: 20, vertical: 6),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(width: 2),
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
              ),
              child: pw.Text(label,
                  style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
            ),
          ),
          pw.SizedBox(height: 8),
        ],
      ),
    );
  }

  String _shortId(String id) =>
      id.length >= 8 ? id.substring(0, 8).toUpperCase() : id.toUpperCase();

  String _p(int n) => n.toString().padLeft(2, '0');
}
