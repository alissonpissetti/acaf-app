class CompanyEnrollment {
  const CompanyEnrollment({
    required this.companyName,
    required this.code,
    this.collaboratorLabel,
    this.collaboratorCpf,
    this.collaboratorEmail,
  });

  final String companyName;
  final String code;
  final String? collaboratorLabel;

  /// CPF validado na ativação corporativa (11 dígitos).
  final String? collaboratorCpf;

  /// E-mail do cadastro do RH, quando disponível.
  final String? collaboratorEmail;
}
