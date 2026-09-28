class CarrierInfo {
  final String name;
  final String iconAsset;
  CarrierInfo(this.name, this.iconAsset);
}

class CarrierDetector {
  static const _cellcard = [
    '011',
    '012',
    '017',
    '061',
    '076',
    '077',
    '078',
    '079',
    '085',
    '089',
    '092',
    '095',
    '099',
  ];
  static const _smart = [
    '010',
    '015',
    '016',
    '069',
    '070',
    '081',
    '086',
    '087',
    '093',
    '098',
    '096',
  ];
  static const _metfone = [
    '031',
    '060',
    '066',
    '067',
    '068',
    '071',
    '088',
    '090',
    '097',
  ];
  static const _qb = ['013', '080', '083', '084'];
  static const _cootel = ['038'];
  static const _seatel = ['018'];

  static CarrierInfo? detect(String phone) {
    final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length < 3) return null;
    final prefix = digits.substring(0, 3);

    if (_cellcard.contains(prefix)) {
      return CarrierInfo('Cellcard', 'assets/icons/cellcard.png');
    }
    if (_smart.contains(prefix)) {
      return CarrierInfo('Smart', 'assets/icons/smart.png');
    }
    if (_metfone.contains(prefix)) {
      return CarrierInfo('Metfone', 'assets/icons/metfone.png');
    }
    if (_qb.contains(prefix)) {
      return CarrierInfo('qb', 'assets/icons/qb.png');
    }
    if (_cootel.contains(prefix)) {
      return CarrierInfo('CooTel', 'assets/icons/cootel.png');
    }
    if (_seatel.contains(prefix)) {
      return CarrierInfo('Seatel', 'assets/icons/seatel.png');
    }

    return null;
  }
}
