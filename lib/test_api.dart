import 'dart:convert';
import 'dart:io';

void main() async {
  final client = HttpClient();
  
  // Login
  final loginReq = await client.postUrl(Uri.parse('http://127.0.0.1:8000/login'));
  loginReq.headers.contentType = ContentType.json;
  loginReq.write(jsonEncode({"username": "duyle", "password": "123456"}));
  final loginRes = await loginReq.close();
  final loginBody = await loginRes.transform(utf8.decoder).join();
  final token = jsonDecode(loginBody)["access_token"];
  
  // Get chores
  final req = await client.getUrl(Uri.parse('http://127.0.0.1:8000/chores'));
  req.headers.add('Authorization', 'Bearer \$token');
  final res = await req.close();
  final body = await res.transform(utf8.decoder).join();
  print(body);
}
