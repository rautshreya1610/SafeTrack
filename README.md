# 🚌 SafeTrack: Real-Time Child Transport Monitoring System

**SafeTrack** is a high-performance, real-time school bus tracking application designed to ensure student safety and provide parents with peace of mind. Built with Flutter and Firebase, it features a dual-sync architecture that connects Parents, Drivers, and Institution Admins in one seamless ecosystem.

---

## 🌟 Key Features

### **For Parents**
- **Live GPS Tracking:** Follow the bus movement in real-time on a road-snapped map.
- **Accurate ETA:** Dynamic calculation based on bus speed and distance.
- **Boarding Notifications:** Instant updates when the child boards or deboards the bus.
- **Digital Absenteeism:** Mark a child absent with a single tap to inform the driver.

### **For Drivers**
- **Route Navigation:** Optimized road paths using OSRM integration.
- **Student Manifest:** Digital list of students to be picked up/dropped off.
- **Emergency SOS:** Instant one-tap alert to the school admin in case of emergencies.
- **Background Tracking:** Continue sharing location even when the app is minimized.

### **For Admins**
- **User Governance:** Review and approve Driver licenses and Parent registrations.
- **Fee Management:** Gate access based on institutional fee payment status.
- **Live Fleet Overview:** Monitor all active bus trips from a centralized dashboard.

---

## 📸 Screenshots

| Login & Admin | Registration | Admin Dashboard |
| :---: | :---: | :---: |
| ![Login Screen](assets/screenshots/login.png) | ![Register Screen](assets/screenshots/register.png) | ![Admin Panel](assets/screenshots/admin.png) |

*(Note: To display images, place your screenshots in the `assets/screenshots/` folder).*

---

## 🛠️ Technical Stack & Engineering

| Role | Details |
| :--- | :--- |
| **Framework** | **Flutter** (Dart) - For high-performance, cross-platform UI. |
| **Database** | **Cloud Firestore** (NoSQL) - Real-time synchronization. |
| **Auth** | **Firebase Auth** - Secure Role-Based Access Control (RBAC). |
| **Maps** | **Flutter Map & OSRM API** - For road-snapped navigation logic. |
| **Architecture** | **Stream-Based Architecture** - Minimizes latency for live tracking. |

---

## 👩‍💻 Lead Engineering Team
- **Shreya (Team Lead):** System Architecture, Map Logic, OSRM Integration, and Custom Branding.
- **Shweta:** Database Modeling, Security Infrastructure, and Real-time Snapshot listeners.

---

## 🚀 Installation & Setup

1. **Clone the repository:**
   ```bash
   git clone https://github.com/YOUR_USERNAME/SafeTrack.git
   ```
2. **Install dependencies:**
   ```bash
   flutter pub get
   ```
3. **Setup Firebase:**
   - Create a project on [Firebase Console](https://console.firebase.google.com/).
   - Add an Android app and download `google-services.json`.
   - Place it in `android/app/`.
4. **Run the app:**
   ```bash
   flutter run
   ```
