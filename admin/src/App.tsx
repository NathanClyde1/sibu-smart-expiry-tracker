import { useEffect, useState } from 'react';
import { BrowserRouter, Navigate, Route, Routes } from 'react-router-dom';
import { getSessionUser, setSignedOutHandler, signOut, type User } from './api';
import Layout from './components/Layout';
import Categories from './pages/Categories';
import Centres from './pages/Centres';
import Login from './pages/Login';
import Overview from './pages/Overview';
import Shops from './pages/Shops';

export default function App() {
  const [user, setUser] = useState<User | null>(null);
  const [booting, setBooting] = useState(true);

  useEffect(() => {
    setSignedOutHandler(() => setUser(null));

    void (async () => {
      // supabase-js restores the persisted session; only admins get a User back.
      setUser(await getSessionUser());
      setBooting(false);
    })();
  }, []);

  async function handleSignOut() {
    await signOut();
    setUser(null);
  }

  if (booting) {
    return (
      <div className="boot">
        <span className="spinner" aria-label="Loading" />
      </div>
    );
  }

  if (!user) return <Login onSignedIn={setUser} />;

  if (user.role !== 'admin') {
    return (
      <div className="boot">
        <div className="notice">
          <h2>Administrator access required</h2>
          <p>
            You are signed in as <strong>{user.email}</strong>, a household account. The recycling
            directory is managed by council administrators only.
          </p>
          <button className="btn" onClick={handleSignOut}>
            Sign out
          </button>
        </div>
      </div>
    );
  }

  return (
    <BrowserRouter>
      <Layout user={user} onSignOut={handleSignOut}>
        <Routes>
          <Route path="/" element={<Overview />} />
          <Route path="/centres" element={<Centres />} />
          <Route path="/shops" element={<Shops />} />
          <Route path="/categories" element={<Categories />} />
          <Route path="*" element={<Navigate to="/" replace />} />
        </Routes>
      </Layout>
    </BrowserRouter>
  );
}
