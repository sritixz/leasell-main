import { BrowserRouter, Routes, Route, Navigate } from 'react-router-dom';
import { AuthProvider, useAuth } from './AuthContext';
import Layout from './components/Layout';
import Login from './pages/Login';
import Dashboard from './pages/Dashboard';
import Users from './pages/Users';
import Listings from './pages/Listings';
import Matches from './pages/Matches';
import Billing from './pages/Billing';
import UserZipFiles from './pages/UserZipFiles';
import PremiumListings from './pages/PremiumListings';
import Plans from './pages/Plans';

function PrivateRoute({ children }) {
  const { isAuth } = useAuth();
  return isAuth ? children : <Navigate to="/login" replace />;
}

function AppRoutes() {
  const { isAuth } = useAuth();
  return (
    <Routes>
      <Route path="/login" element={isAuth ? <Navigate to="/" replace /> : <Login />} />
      <Route path="/" element={<PrivateRoute><Layout /></PrivateRoute>}>
        <Route index element={<Dashboard />} />
        <Route path="users" element={<Users />} />
        <Route path="zip-files" element={<UserZipFiles />} />
        <Route path="listings" element={<Listings />} />
        <Route path="matches" element={<Matches />} />
        <Route path="billing" element={<Billing />} />
        <Route path="premium-listings" element={<PremiumListings />} />
        <Route path="plans" element={<Plans />} />
      </Route>
    </Routes>
  );
}

export default function App() {
  return (
    <BrowserRouter>
      <AuthProvider>
        <AppRoutes />
      </AuthProvider>
    </BrowserRouter>
  );
}
