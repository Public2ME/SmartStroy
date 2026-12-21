typedef SupplierJson = Map<String, dynamic>;

class SupplierRecord {
  const SupplierRecord({
    required this.id,
    required this.name,
    required this.taxId,
    required this.registrationCountry,
    required this.address,
    required this.contactPerson,
    required this.email,
    required this.phone,
  });

  factory SupplierRecord.fromJson(SupplierJson json) => SupplierRecord(
    id: json['id']?.toString() ?? '',
    name: json['name']?.toString() ?? '',
    taxId: json['taxId']?.toString() ?? '',
    registrationCountry: json['registrationCountry']?.toString() ?? 'RB',
    address: json['address']?.toString() ?? '',
    contactPerson: json['contactPerson']?.toString() ?? '',
    email: json['email']?.toString() ?? '',
    phone: json['phone']?.toString() ?? '',
  );

  final String id;
  final String name;
  final String taxId;
  final String registrationCountry;
  final String address;
  final String contactPerson;
  final String email;
  final String phone;
}
