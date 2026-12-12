import 'package:flutter/foundation.dart';

/// بتزيد بعد أي قرار أو إشعار جديد: التابات والعدّادات بتحدّث نفسها منها.
final ValueNotifier<int> productsRevision = ValueNotifier<int>(0);

void notifyProductsChanged() => productsRevision.value++;
