# Security Setup Guide

## 🔐 Important: Configuration Files Setup

This project uses sensitive configuration files that are **NOT** tracked in Git for security reasons.

### Required Configuration Files

After cloning this repository, you need to create the following files:

#### 1. **Root Directory**
- Copy `dotenv.example` to `dotenv` and fill in your API URL
- Copy `cors.json.example` to `cors.json` and configure your allowed origins

#### 2. **Firebase Configuration**
- Run `flutterfire configure` to generate `lib/firebase_options.dart`
- Download `google-services.json` from Firebase Console → Project Settings → Your App (Android)
- Place it in `android/app/google-services.json`
- Download `GoogleService-Info.plist` from Firebase Console (iOS)
- Place it in `ios/Runner/GoogleService-Info.plist`

#### 3. **Functions Directory**
- Copy `functions/.env.example` to `functions/.env` and configure your app base URL

#### 4. **Constants (API Keys)**
- Update `lib/theme/constants.dart` with your Google Maps API key
- **DO NOT** commit this file after adding real API keys

### Setup Steps

1. Clone the repository:
   ```bash
   git clone <repository-url>
   cd <project-directory>
   ```

2. Install dependencies:
   ```bash
   flutter pub get
   cd functions && npm install && cd ..
   ```

3. Configure Firebase:
   ```bash
   flutterfire configure
   ```

4. Create configuration files from templates:
   ```bash
   cp dotenv.example dotenv
   cp cors.json.example cors.json
   cp functions/.env.example functions/.env
   ```

5. Edit each file with your actual configuration values

6. Download Firebase configuration files from Firebase Console

### ⚠️ Security Warning

**NEVER commit these files to Git:**
- `dotenv`
- `assets/dotenv`
- `cors.json`
- `firebase_options.dart`
- `google-services.json`
- `GoogleService-Info.plist`
- `functions/.env`
- Any file with API keys or secrets

These files are already listed in `.gitignore` and will not be tracked.

### API Key Restrictions

Remember to restrict your API keys in respective consoles:
- **Google Maps API**: Restrict by HTTP referrer or IP address
- **Firebase API Keys**: Configure app restrictions in Firebase Console
- **Stripe Keys**: Use test keys for development

### Need Help?

Contact the development team for the correct configuration values.
