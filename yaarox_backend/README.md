# Yaarox Backend - Node.js + MongoDB

## ✅ Setup Instructions

### 1️⃣ Prerequisites
- Node.js installed (v16 or above)
- MongoDB installed locally OR MongoDB Atlas account
- npm or yarn package manager

### 2️⃣ Installation

```bash
# Navigate to backend directory
cd yaarox_backend

# Install dependencies
npm install

# Or with yarn
yarn install
```

### 3️⃣ MongoDB Setup

#### Option A: Local MongoDB
```bash
# Install MongoDB Community Edition
# Start MongoDB service (Windows)
mongod

# Or on macOS with Homebrew
brew services start mongodb-community
```

#### Option B: MongoDB Atlas (Cloud)
1. Go to [MongoDB Atlas](https://www.mongodb.com/cloud/atlas)
2. Create a free account
3. Create a cluster
4. Get connection string
5. Update `.env` file with your connection string

### 4️⃣ Environment Variables (.env)
```env
PORT=5000
MONGODB_URI=mongodb://localhost:27017/yaarox
JWT_SECRET=your_super_secret_jwt_key_change_this_in_production_12345
NODE_ENV=development
ALLOWED_ORIGINS=http://localhost:8080,http://10.0.2.2:5000
```

### 5️⃣ Start Backend Server

```bash
# Development mode (with auto-reload)
npm run dev

# Production mode
npm start
```

The server will run on `http://localhost:5000`

---

## 🔌 API Endpoints

### 📝 Authentication Routes

#### Sign Up
```
POST /api/auth/signup
Content-Type: application/json

{
  "username": "john_doe",
  "email": "john@example.com",
  "password": "password123"
}

Response (201):
{
  "success": true,
  "message": "User registered successfully",
  "token": "eyJhbGciOiJIUzI1NiIs...",
  "user": {
    "id": "507f1f77bcf86cd799439011",
    "username": "john_doe",
    "email": "john@example.com"
  }
}
```

#### Login
```
POST /api/auth/login
Content-Type: application/json

{
  "username": "john_doe",
  "password": "password123"
}

Response (200):
{
  "success": true,
  "message": "Login successful",
  "token": "eyJhbGciOiJIUzI1NiIs...",
  "user": {
    "id": "507f1f77bcf86cd799439011",
    "username": "john_doe",
    "email": "john@example.com"
  }
}
```

#### Logout
```
POST /api/auth/logout
Content-Type: application/json
Authorization: Bearer <token>

Response (200):
{
  "success": true,
  "message": "Logged out successfully. Please remove the token from local storage."
}
```

#### Get Current User (Protected Route)
```
GET /api/auth/me
Authorization: Bearer <token>

Response (200):
{
  "success": true,
  "user": {
    "id": "507f1f77bcf86cd799439011",
    "username": "john_doe",
    "email": "john@example.com",
    "createdAt": "2024-01-26T10:30:00.000Z"
  }
}
```

---

## 🔒 Security Features

- ✅ **Password Hashing**: Bcryptjs with salt rounds 10
- ✅ **JWT Tokens**: Secure token-based authentication (30 days expiry)
- ✅ **Protected Routes**: Middleware for auth verification
- ✅ **Error Handling**: Proper error messages and status codes
- ✅ **Data Validation**: Input validation for email and password

---

## 📊 Database Schema (MongoDB)

### User Collection
```javascript
{
  _id: ObjectId,
  username: String (unique, required),
  email: String (unique, required),
  password: String (hashed, required),
  createdAt: Date,
  updatedAt: Date
}
```

---

## 🔗 Flutter Frontend Integration

### Login Endpoint
The Flutter app expects:
```
POST http://10.0.2.2:5000/api/auth/login
```

### Signup Endpoint
```
POST http://10.0.2.2:5000/api/auth/signup
```

### Token Storage
Tokens are stored in SharedPreferences:
- `token`: JWT token
- `username`: User's username
- `userId`: User's MongoDB ID

### Logout
The Flutter app removes the token from local storage:
```dart
final prefs = await SharedPreferences.getInstance();
await prefs.remove('token');
await prefs.remove('username');
await prefs.remove('userId');
```

## Notifications and FCM

The notification API stores notifications in MongoDB before publishing them to
authenticated Server-Sent Events clients or attempting an FCM push. It also
supports unread counts, cursor pagination, read/delete operations, preferences,
and per-account device tokens under `/api/notifications`.

To enable Android/iOS push delivery:

1. Configure a Firebase project for the mobile app and supply the Firebase app
   values to Flutter as `FIREBASE_API_KEY`, `FIREBASE_APP_ID`,
   `FIREBASE_MESSAGING_SENDER_ID`, and `FIREBASE_PROJECT_ID` Dart defines.
   `FIREBASE_STORAGE_BUCKET` is optional.
2. Configure Firebase Cloud Messaging/APNs for each target platform and grant
   notification permission on the device.
3. Configure `GOOGLE_APPLICATION_CREDENTIALS` on the backend to point to a
   Firebase service-account JSON file held outside the repository. Never commit
   that file or its contents.

If these values are not configured, in-app notifications and SSE continue to
work and push deliveries remain queued for later retry. The repository does not
include Firebase project configuration or service-account credentials.

---

## 🧪 Testing with Postman

1. Download [Postman](https://www.postman.com/downloads/)
2. Import the requests:
   - **POST** http://localhost:5000/api/auth/signup
   - **POST** http://localhost:5000/api/auth/login
   - **POST** http://localhost:5000/api/auth/logout (with Authorization header)
   - **GET** http://localhost:5000/api/auth/me (with Authorization header)

3. For protected routes, add header:
   ```
   Authorization: Bearer <your_token>
   ```

---

## ❌ Error Handling

| Status Code | Error | Solution |
|---|---|---|
| 400 | Missing required fields | Fill all fields |
| 401 | Invalid credentials | Check username/password |
| 409 | User already exists | Use different email/username |
| 500 | Server error | Check MongoDB connection |

---

## 📁 Project Structure
```
yaarox_backend/
├── config/
│   └── db.js                 # MongoDB connection
├── controllers/
│   └── authController.js     # Auth logic (signup, login, logout)
├── middlewares/
│   └── auth.js               # JWT verification middleware
├── models/
│   └── User.js               # User schema
├── routes/
│   └── authRoutes.js         # API routes
├── .env                      # Environment variables
├── server.js                 # Main server file
└── package.json              # Dependencies
```

---

## 🚀 Performance Tips

1. **Use MongoDB Atlas** for better performance
2. **Enable caching** for frequently accessed data
3. **Use connection pooling** in production
4. **Set proper indexes** on unique fields

---

## 🔐 Production Checklist

- [ ] Change JWT_SECRET to a strong random initialValue
- [ ] Use environment variables for sensitive data
- [ ] Enable HTTPS
- [ ] Setup CORS properly for your domain
- [ ] Add rate limiting
- [ ] Setup proper logging
- [ ] Enable MongoDB authentication
- [ ] Use MongoDB Atlas IP whitelist

---

## 📞 Support

For issues or questions:
1. Check MongoDB connection: `mongodb://localhost:27017/yaarox`
2. Verify environment variables in `.env`
3. Check server logs for errors
4. Ensure Flutter app is pointing to correct backend URL

---

**Happy coding! 🎉**
