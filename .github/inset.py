p='lib/main.dart';s=open(p).read()
a="child: Directionality(textDirection: TextDirection.rtl, child: c!)),"
assert a in s
s=s.replace(a,"child: MediaQuery(data: MediaQuery.of(_).copyWith(padding: const EdgeInsets.only(top: 59, bottom: 34), viewPadding: const EdgeInsets.only(top: 59, bottom: 34)), child: Directionality(textDirection: TextDirection.rtl, child: c!))),")
open(p,'w').write(s)
