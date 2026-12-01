// Holds the logged-in user and their login token for the whole app
Map<String, dynamic>? currentUser;
String? authToken;

bool get isAdmin => currentUser?['role'] == 'admin';

/// Headers for requests that change data. The server reads who you are from the token.
Map<String, String> authHeaders({bool json = true}) => {
      if (json) 'Content-Type': 'application/json',
      if (authToken != null) 'Authorization': 'Bearer $authToken',
    };

void logout() {
  currentUser = null;
  authToken = null;
}
