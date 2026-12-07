import 'models.dart';

class FlexOption {
  const FlexOption({
    required this.tenorMonths,
    required this.downPayment,
    required this.financedAmount,
    required this.financingCharge,
    required this.totalPayable,
    required this.monthlyInstallment,
    required this.bookingFee,
    required this.merchantFee,
    required this.dueToday,
    required this.schedule,
    this.aprDisclosure = '',
  });

  final int tenorMonths;
  final String downPayment;
  final String financedAmount;
  final String financingCharge;
  final String totalPayable;
  final String monthlyInstallment;
  final String bookingFee;
  final String merchantFee;
  final String dueToday;
  final List<FlexInstalment> schedule;
  final String aprDisclosure;

  factory FlexOption.fromJson(Map<String, dynamic> json) => FlexOption(
    tenorMonths: asInt(json['tenor_months']),
    downPayment: asString(json['down_payment']) ?? '0',
    financedAmount: asString(json['financed_amount']) ?? '0',
    financingCharge: asString(json['financing_charge']) ?? '0',
    totalPayable: asString(json['total_payable']) ?? '0',
    monthlyInstallment: asString(json['monthly_installment']) ?? '0',
    bookingFee: asString(json['booking_fee']) ?? '0',
    merchantFee: asString(json['merchant_fee']) ?? '0',
    dueToday:
        asString(json['due_today']) ??
        '${(num.tryParse(asString(json['down_payment']) ?? '0') ?? 0) + (num.tryParse(asString(json['booking_fee']) ?? '0') ?? 0)}',
    schedule: asMapList(json['schedule']).map(FlexInstalment.fromJson).toList(),
    aprDisclosure: asString(json['apr_disclosure']) ?? '',
  );
}

class FlexInstalment {
  const FlexInstalment({
    required this.sequence,
    required this.dueDate,
    required this.amount,
    this.status = 'scheduled',
    this.id,
    this.amountPaid = '0',
  });

  final int sequence;
  final String dueDate;
  final String amount;
  final String status;
  final String? id;
  final String amountPaid;

  factory FlexInstalment.fromJson(Map<String, dynamic> json) => FlexInstalment(
    sequence: asInt(json['sequence']),
    dueDate: asString(json['due_date']) ?? '',
    amount: asString(json['amount']) ?? '0',
    status: asString(json['status']) ?? 'scheduled',
    id: asString(json['id']),
    amountPaid: asString(json['amount_paid']) ?? '0',
  );
}
