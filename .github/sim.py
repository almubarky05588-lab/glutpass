p='lib/ui.dart';s=open(p).read();s=s.replace("final shellTab = ValueNotifier<int>(0);","final shellTab = ValueNotifier<int>(1);");open(p,'w').write(s)
import re
p='lib/main.dart';s=open(p).read();s=s.replace("  await Push.init();\n","");s=s.replace("home: _onboarding\n","home: 1 > 2\n");assert "1 > 2" in s;open(p,'w').write(s)
p='lib/screens/map.dart';s=open(p).read();s=s.replace("    _fit(pins);\n  }\n","    _fit(pins);\n    Future.delayed(const Duration(seconds: 25), () => _select(pins.firstWhere((e) => e.place.logo != null)));\n  }\n",1);open(p,'w').write(s)
