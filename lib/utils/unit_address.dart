/// Formata endereço cadastral da unidade (espelha o portal parceiro).
class UnitAddressFormat {
  static ({String city, String state}) parseCityState(String city, String? state) {
    final st = state?.trim();
    if (st != null && st.isNotEmpty) {
      return (city: city.trim(), state: st.toUpperCase());
    }
    final match = RegExp(r'^(.+?)/([A-Za-z]{2})$').firstMatch(city.trim());
    if (match != null) {
      return (city: match.group(1)!.trim(), state: match.group(2)!.toUpperCase());
    }
    return (city: city.trim(), state: '');
  }

  static String formatZip(String? zip) {
    final digits = (zip ?? '').replaceAll(RegExp(r'\D'), '');
    if (digits.length <= 5) return digits;
    return '${digits.substring(0, 5)}-${digits.substring(5)}';
  }

  /// Linhas para exibição (rua, complemento, bairro/cidade, CEP).
  static List<String> lines({
    required String? address,
    required String? number,
    required String? complement,
    required String neighborhood,
    required String city,
    required String? state,
    required String? zip,
  }) {
    final parsed = parseCityState(city, state);
    final lines = <String>[];

    final street = address?.trim();
    if (street != null && street.isNotEmpty) {
      var line = street;
      final num = number?.trim();
      if (num != null && num.isNotEmpty) line += ', $num';
      lines.add(line);
    }

    final comp = complement?.trim();
    if (comp != null && comp.isNotEmpty) lines.add(comp);

    final nb = neighborhood.trim();
    if (nb.isNotEmpty) lines.add(nb);

    final cityLabel = parsed.state.isNotEmpty ? '${parsed.city}/${parsed.state}' : parsed.city;
    if (cityLabel.isNotEmpty) lines.add(cityLabel);

    final cep = formatZip(zip);
    if (cep.length >= 8) lines.add('CEP $cep');

    return lines;
  }

  static String singleLine({
    required String? address,
    required String? number,
    required String? complement,
    required String neighborhood,
    required String city,
    required String? state,
    required String? zip,
  }) {
    final parts = lines(
      address: address,
      number: number,
      complement: complement,
      neighborhood: neighborhood,
      city: city,
      state: state,
      zip: zip,
    );
    if (parts.isEmpty) return '';
    return parts.join(' — ');
  }
}