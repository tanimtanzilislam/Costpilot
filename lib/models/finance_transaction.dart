enum TransactionType { income, expense }

class FinanceTransaction {
  const FinanceTransaction({
    required this.id,
    required this.type,
    required this.title,
    required this.category,
    required this.amount,
    required this.date,
    required this.paymentMethod,
  });

  final String id;
  final TransactionType type;
  final String title;
  final String category;
  final double amount;
  final DateTime date;
  final String paymentMethod;

  Map<String, Object> toJson() => {
        'id': id,
        'type': type.name,
        'title': title,
        'category': category,
        'amount': amount,
        'date': date.toIso8601String(),
        'paymentMethod': paymentMethod,
      };

  factory FinanceTransaction.fromJson(Map<String, dynamic> json) {
    return FinanceTransaction(
      id: json['id'] as String,
      type: TransactionType.values.byName(json['type'] as String),
      title: json['title'] as String,
      category: json['category'] as String,
      amount: (json['amount'] as num).toDouble(),
      date: DateTime.parse(json['date'] as String),
      paymentMethod: json['paymentMethod'] as String,
    );
  }
}

class FinanceCategory {
  const FinanceCategory({
    required this.name,
    required this.icon,
    required this.budget,
  });

  final String name;
  final String icon;
  final double budget;
}

const expenseCategories = <FinanceCategory>[
  FinanceCategory(name: 'Food & dining', icon: '🍜', budget: 12000),
  FinanceCategory(name: 'Transport', icon: '🚕', budget: 8000),
  FinanceCategory(name: 'Shopping', icon: '🛍️', budget: 10000),
  FinanceCategory(name: 'Bills & utilities', icon: '💡', budget: 15000),
  FinanceCategory(name: 'Health', icon: '💊', budget: 7000),
  FinanceCategory(name: 'Entertainment', icon: '🎬', budget: 5000),
  FinanceCategory(name: 'Other', icon: '✦', budget: 8000),
];

const incomeCategories = <String>[
  'Salary',
  'Freelance',
  'Investment',
  'Gift',
  'Other',
];

const paymentMethods = <String>[
  'Mobile wallet',
  'Cash',
  'Card',
  'Bank transfer',
];
