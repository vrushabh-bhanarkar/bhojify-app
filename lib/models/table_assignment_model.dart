class TableAssignmentModel {
  final int id;
  final int tableId;
  final int waiterId;

  TableAssignmentModel({
    required this.id,
    required this.tableId,
    required this.waiterId,
  });

  factory TableAssignmentModel.fromJson(Map<String, dynamic> json) {
    return TableAssignmentModel(
      id: json['id'] ?? 0,
      tableId: json['table_id'] ?? 0,
      waiterId: json['waiter_id'] ?? 0,
    );
  }
}
