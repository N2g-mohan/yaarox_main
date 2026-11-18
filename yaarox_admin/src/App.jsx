import React from 'react';
import { BrowserRouter, Routes, Route, Navigate } from 'react-router-dom';
import { AuthProvider } from './context/AuthContext';
import ProtectedRoute from './components/ProtectedRoute';
import Layout from './components/Layout';

import Login from './pages/Login';
import Dashboard from './pages/Dashboard';
import Users from './pages/Users';
import VerificationRequests from './pages/VerificationRequests';
import Admins from './pages/Admins';
import Posts from './pages/Posts';
import Reels from './pages/Reels';
import Reports from './pages/Reports';
import Challenges from './pages/Challenges';
import AuditLogs from './pages/AuditLogs';
import Settings from './pages/Settings';
import Feedback from './pages/Feedback';

export function App() {
  return (
    <AuthProvider>
      <BrowserRouter>
        <Routes>
          {/* Public Login Route */}
          <Route path="/login" element={<Login />} />

          {/* Protected Admin Routes */}
          <Route element={<ProtectedRoute />}>
            <Route path="/" element={<Navigate to="/admin/dashboard" replace />} />
            
            <Route element={<Layout title="Dashboard Overview" />}>
              <Route path="/admin/dashboard" element={<Dashboard />} />
            </Route>

            <Route element={<Layout title="User Management" />}>
              <Route path="/admin/users" element={<Users />} />
            </Route>

            <Route element={<Layout title="Verification Requests" />}>
              <Route path="/admin/verification-requests" element={<VerificationRequests />} />
            </Route>

            <Route element={<Layout title="Admin & Staff Management" />}>
              <Route path="/admin/admins" element={<Admins />} />
            </Route>

            <Route element={<Layout title="Post Content Moderation" />}>
              <Route path="/admin/posts" element={<Posts />} />
            </Route>

            <Route element={<Layout title="Reels Moderation" />}>
              <Route path="/admin/reels" element={<Reels />} />
            </Route>

            <Route element={<Layout title="Moderation Reports Queue" />}>
              <Route path="/admin/reports" element={<Reports />} />
            </Route>

            <Route element={<Layout title="YaaroX Support Studio" />}>
              <Route path="/admin/feedback" element={<Feedback />} />
            </Route>

            <Route element={<Layout title="Challenge Templates" />}>
              <Route path="/admin/challenges" element={<Challenges />} />
            </Route>

            <Route element={<Layout title="Admin Settings" />}>
              <Route path="/admin/settings" element={<Settings />} />
            </Route>

            {/* Privileged Audit Logs (Super Admin / Admin) */}
            <Route element={<ProtectedRoute allowedRoles={['super_admin', 'admin']} />}>
              <Route element={<Layout title="Audit Trail Logs" />}>
                <Route path="/admin/audit-logs" element={<AuditLogs />} />
              </Route>
            </Route>
          </Route>

          {/* Catch-all redirect */}
          <Route path="*" element={<Navigate to="/admin/dashboard" replace />} />
        </Routes>
      </BrowserRouter>
    </AuthProvider>
  );
}

export default App;
