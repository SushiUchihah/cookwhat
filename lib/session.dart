Map<String, dynamic>? currentUser;
String? authToken;

bool get isAdmin => currentUser?['role'] == 'admin';

Map<String, String> authHeaders({bool json = true}) => {
      if (json) 'Content-Type': 'application/json',
      if (authToken != null) 'Authorization': 'Bearer $authToken',
    };

void logout() {
  currentUser = null;
  authToken = null;
}
