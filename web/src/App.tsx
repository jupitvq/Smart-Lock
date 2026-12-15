import { lazy, Suspense, type ReactNode } from 'react';
import { BrowserRouter, Navigate, Route, Routes } from 'react-router-dom';
import { Center } from 'styled-system/jsx';
import { Spinner, Toaster } from '@/components/ui';
import { RouteFallbackSkeleton } from '@/components/PageSkeletons';
import { AuthProvider, useAuth } from '@/context/AuthContext';
import { ThemeProvider } from '@/context/ThemeContext';
import { Layout } from '@/components/Layout';

const LoginPage = lazy(() =>
  import('@/pages/LoginPage').then((m) => ({ default: m.LoginPage })),
);
const LockListPage = lazy(() =>
  import('@/pages/LockListPage').then((m) => ({ default: m.LockListPage })),
);
const LockDetailPage = lazy(() =>
  import('@/pages/LockDetailPage').then((m) => ({ default: m.LockDetailPage })),
);
const AutomationsPage = lazy(() =>
  import('@/pages/AutomationsPage').then((m) => ({
    default: m.AutomationsPage,
  })),
);
const AlertsPage = lazy(() =>
  import('@/pages/AlertsPage').then((m) => ({ default: m.AlertsPage })),
);
const AccountSettingsPage = lazy(() =>
  import('@/pages/AccountSettingsPage').then((m) => ({
    default: m.AccountSettingsPage,
  })),
);

function ProtectedRoute({ children }: { children: ReactNode }) {
  const { user, loading } = useAuth();

  if (loading) {
    return (
      <Center minH="100vh" bg="gray.2">
        <Spinner size="lg" colorPalette="indigo" />
      </Center>
    );
  }

  if (!user) {
    return <Navigate to="/login" replace />;
  }

  return (
    <Layout>
      <Suspense fallback={<RouteFallbackSkeleton />}>{children}</Suspense>
    </Layout>
  );
}

export function App() {
  return (
    <ThemeProvider>
      <AuthProvider>
        <BrowserRouter>
          <Routes>
            <Route
              path="/login"
              element={
                <Suspense
                  fallback={
                    <Center minH="100vh" bg="gray.2">
                      <Spinner size="lg" colorPalette="indigo" />
                    </Center>
                  }
                >
                  <LoginPage />
                </Suspense>
              }
            />
            <Route
              path="/"
              element={
                <ProtectedRoute>
                  <LockListPage />
                </ProtectedRoute>
              }
            />
            <Route
              path="/locks/:lockId"
              element={
                <ProtectedRoute>
                  <LockDetailPage />
                </ProtectedRoute>
              }
            />
            <Route
              path="/automations"
              element={
                <ProtectedRoute>
                  <AutomationsPage />
                </ProtectedRoute>
              }
            />
            <Route
              path="/alerts"
              element={
                <ProtectedRoute>
                  <AlertsPage />
                </ProtectedRoute>
              }
            />
            <Route
              path="/account"
              element={
                <ProtectedRoute>
                  <AccountSettingsPage />
                </ProtectedRoute>
              }
            />
            <Route path="*" element={<Navigate to="/" replace />} />
          </Routes>
        </BrowserRouter>
        <Toaster />
      </AuthProvider>
    </ThemeProvider>
  );
}

export default App;
