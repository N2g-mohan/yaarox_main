import React, { createContext, useContext, useState, useEffect } from 'react';
import api from '../api/axiosInstance';

const AuthContext = createContext();

export const AuthProvider = ({ children }) => {
  const [admin, setAdmin] = useState(null);
  const [token, setToken] = useState(localStorage.getItem('yaarox_admin_token') || null);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    const verifySession = async () => {
      if (!token) {
        setLoading(false);
        return;
      }

      try {
        const response = await api.get('/admin/auth/me');
        if (response.data.success) {
          setAdmin(response.data.admin);
        } else {
          logout();
        }
      } catch (err) {
        console.error('Session verification failed:', err);
        logout();
      } finally {
        setLoading(false);
      }
    };

    verifySession();
  }, [token]);

  const login = async (identifier, password) => {
    try {
      const response = await api.post('/admin/auth/login', {
        username: identifier,
        password,
      });

      if (response.data.success) {
        const { token: newToken, admin: adminData } = response.data;
        localStorage.setItem('yaarox_admin_token', newToken);
        localStorage.setItem('yaarox_admin_user', JSON.stringify(adminData));
        setToken(newToken);
        setAdmin(adminData);
        return { success: true };
      }
      return { success: false, message: response.data.message || 'Login failed' };
    } catch (error) {
      const msg = error.response?.data?.message || error.message || 'Login failed';
      return { success: false, message: msg };
    }
  };

  const logout = () => {
    localStorage.removeItem('yaarox_admin_token');
    localStorage.removeItem('yaarox_admin_user');
    setToken(null);
    setAdmin(null);
  };

  const hasRole = (...roles) => {
    if (!admin) return false;
    return roles.includes(admin.role);
  };

  return (
    <AuthContext.Provider value={{ admin, token, loading, login, logout, hasRole }}>
      {children}
    </AuthContext.Provider>
  );
};

export const useAuth = () => useContext(AuthContext);
