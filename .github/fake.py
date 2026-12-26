p='lib/screens/account.dart';s=open(p).read()
f="{'name':'سارة أحمد','city':'الرياض','celiac':true,'gender':'female','avatar':null,'votes':12,'subs':3,'email':'user@example.com'}"
s=s.replace("Map<String, dynamic>? _me;","Map<String, dynamic>? _me = "+f+";",1).replace("          _me = null;","          _me = "+f+";",1)
open(p,'w').write(s)
