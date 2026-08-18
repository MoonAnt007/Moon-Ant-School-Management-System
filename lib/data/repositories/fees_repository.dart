import '../../core/api_client.dart';
import '../../models/app_models.dart';

class FeesRepository {
  Future<List<FeeDetail>> fetchFees(String studentId) async {
    final invoices = (await ApiClient.get('/fee-invoices', query: {'student_id': studentId})) as List;
    if (invoices.isEmpty) return [];

    final balances = (await ApiClient.get('/fee-invoices/balances', query: {'student_id': studentId})) as List;
    final balanceByInvoice = {for (final b in balances) b['invoice_id'] as String: b as Map<String, dynamic>};

    final fees = <FeeDetail>[];
    for (final invoice in invoices) {
      final structure = await ApiClient.get('/fee-structures/${invoice['fee_structure_id']}');
      final balance = balanceByInvoice[invoice['id']];
      final total = ((balance?['total_amount'] ?? invoice['total_amount']) as num).round();
      final paid = ((balance?['paid_amount'] ?? 0) as num).round();
      fees.add(FeeDetail(
        id: invoice['id'] as String,
        term: (structure['term'] as String?) ?? 'Fee',
        totalAmount: total,
        paidAmount: paid,
        dueDate: invoice['due_date'] as String,
      ));
    }
    return fees;
  }

  Future<void> payFee(String invoiceId, int amount) async {
    await ApiClient.post('/fee-invoices/$invoiceId/pay', body: {
      'amount': amount,
      'method': 'app',
      'transaction_ref': null,
    });
  }
}
