import { useEffect, useMemo, useState, type FormEvent } from 'react';
import {
  createShop,
  deleteShop,
  listShops,
  updateShop,
  type Shop,
  type ShopType,
} from '../api';
import { Field, Modal } from '../components/Modal';
import { geocodeAddress } from '../api';

interface Draft {
  name: string;
  address: string;
  latitude: string;
  longitude: string;
  shopType: ShopType;
  openingHours: string;
  isVerified: boolean;
}

const emptyDraft: Draft = {
  name: '',
  address: '',
  latitude: '2.2878',
  longitude: '111.8305',
  shopType: 'Hardware',
  openingHours: '',
  isVerified: false,
};

function toDraft(shop: Shop): Draft {
  return {
    name: shop.name,
    address: shop.address,
    latitude: String(shop.latitude),
    longitude: String(shop.longitude),
    shopType: shop.shopType,
    openingHours: shop.openingHours ?? '',
    isVerified: shop.isVerified,
  };
}

export default function Shops() {
  const [shops, setShops] = useState<Shop[]>([]);
  const [query, setQuery] = useState('');
  const [editing, setEditing] = useState<Shop | 'new' | null>(null);
  const [draft, setDraft] = useState<Draft>(emptyDraft);
  const [error, setError] = useState<string | null>(null);
  const [formError, setFormError] = useState<string | null>(null);
  const [geocoding, setGeocoding] = useState(false);
  const [geoNote, setGeoNote] = useState<string | null>(null);

  async function autoFillCoordinates() {
    setFormError(null);
    setGeoNote(null);
    setGeocoding(true);
    try {
      const found = await geocodeAddress(draft.address);
      setDraft((current) => ({ ...current, latitude: found.latitude, longitude: found.longitude }));
      setGeoNote(`Pinned: ${found.displayName}`);
    } catch (err) {
      setFormError(err instanceof Error ? err.message : 'Could not look up address');
    } finally {
      setGeocoding(false);
    }
  }
  const [busy, setBusy] = useState(false);

  async function load() {
    try {
      setShops(await listShops());
      setError(null);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Could not load shops');
    }
  }

  useEffect(() => {
    void load();
  }, []);

  const visible = useMemo(() => {
    const needle = query.trim().toLowerCase();
    if (!needle) return shops;
    return shops.filter(
      (shop) =>
        shop.name.toLowerCase().includes(needle) ||
        shop.address.toLowerCase().includes(needle) ||
        shop.shopType.toLowerCase().includes(needle),
    );
  }, [shops, query]);

  function openNew() {
    setDraft(emptyDraft);
    setFormError(null);
    setEditing('new');
  }

  function openEdit(shop: Shop) {
    setDraft(toDraft(shop));
    setFormError(null);
    setEditing(shop);
  }

  async function submit(event: FormEvent) {
    event.preventDefault();
    setFormError(null);

    const latitude = Number(draft.latitude);
    const longitude = Number(draft.longitude);
    if (!Number.isFinite(latitude) || latitude < -90 || latitude > 90) {
      setFormError('Latitude must be between -90 and 90.');
      return;
    }
    if (!Number.isFinite(longitude) || longitude < -180 || longitude > 180) {
      setFormError('Longitude must be between -180 and 180.');
      return;
    }

    const payload = {
      name: draft.name.trim(),
      address: draft.address.trim(),
      latitude,
      longitude,
      shopType: draft.shopType,
      openingHours: draft.openingHours.trim() || null,
      isVerified: draft.isVerified,
    };

    setBusy(true);
    try {
      if (editing === 'new') {
        await createShop(payload);
      } else if (editing) {
        await updateShop(editing.id, payload);
      }
      setEditing(null);
      await load();
    } catch (err) {
      setFormError(err instanceof Error ? err.message : 'Could not save shop');
    } finally {
      setBusy(false);
    }
  }

  async function remove(shop: Shop) {
    if (!window.confirm(`Remove "${shop.name}"? The mobile app will stop showing it after its next sync.`)) {
      return;
    }
    try {
      await deleteShop(shop.id);
      await load();
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Could not delete shop');
    }
  }

  async function toggleVerified(shop: Shop) {
    try {
      await updateShop(shop.id, { isVerified: !shop.isVerified });
      await load();
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Could not update shop');
    }
  }

  return (
    <>
      <header className="page-head">
        <div>
          <h1>Composting shops</h1>
          <p className="muted">Hardware stores and nurseries selling home-composting supplies.</p>
        </div>
        <button className="btn btn-primary" onClick={openNew}>
          Add shop
        </button>
      </header>

      {error && <div className="alert">{error}</div>}

      <div className="card">
        <div className="toolbar">
          <input
            type="search"
            placeholder="Search name, address or type…"
            value={query}
            onChange={(event) => setQuery(event.target.value)}
            aria-label="Search shops"
          />
          <span className="muted count">
            {visible.length} of {shops.length}
          </span>
        </div>

        <div className="table-wrap">
          <table>
            <thead>
              <tr>
                <th>Shop</th>
                <th>Type</th>
                <th>Status</th>
                <th className="right">Actions</th>
              </tr>
            </thead>
            <tbody>
              {visible.map((shop) => (
                <tr key={shop.id}>
                  <td>
                    <strong>{shop.name}</strong>
                    <small className="block">{shop.address}</small>
                    {shop.openingHours && <small className="block muted">{shop.openingHours}</small>}
                  </td>
                  <td>
                    <span className="chip">{shop.shopType}</span>
                  </td>
                  <td>
                    <button
                      className={`badge badge-toggle ${shop.isVerified ? 'badge-verified' : 'badge-pending'}`}
                      onClick={() => void toggleVerified(shop)}
                      title="Toggle verified"
                    >
                      {shop.isVerified ? 'Verified' : 'Needs review'}
                    </button>
                  </td>
                  <td className="right">
                    <button className="btn btn-quiet" onClick={() => openEdit(shop)}>
                      Edit
                    </button>
                    <button className="btn btn-danger" onClick={() => void remove(shop)}>
                      Delete
                    </button>
                  </td>
                </tr>
              ))}
              {visible.length === 0 && (
                <tr>
                  <td colSpan={4} className="empty">
                    No shops match that search.
                  </td>
                </tr>
              )}
            </tbody>
          </table>
        </div>
      </div>

      {editing && (
        <Modal
          title={editing === 'new' ? 'Add composting shop' : 'Edit composting shop'}
          onClose={() => setEditing(null)}
        >
          <form className="modal-body" onSubmit={submit}>
            {formError && <div className="alert">{formError}</div>}

            <Field label="Name">
              <input
                required
                minLength={2}
                value={draft.name}
                onChange={(event) => setDraft({ ...draft, name: event.target.value })}
                placeholder="Sibu Hardware Trading"
              />
            </Field>

            <Field label="Address">
              <input
                required
                minLength={5}
                value={draft.address}
                onChange={(event) => setDraft({ ...draft, address: event.target.value })}
                placeholder="Jalan Tuanku Osman, 96000 Sibu"
              />
            </Field>

            <div className="field-row">
              <Field label="Latitude">
                <input
                  required
                  inputMode="decimal"
                  value={draft.latitude}
                  onChange={(event) => setDraft({ ...draft, latitude: event.target.value })}
                />
              </Field>
              <Field label="Longitude">
                <input
                  required
                  inputMode="decimal"
                  value={draft.longitude}
                  onChange={(event) => setDraft({ ...draft, longitude: event.target.value })}
                />
              </Field>
            </div>

            <div style={{ marginTop: '-4px', marginBottom: '12px' }}>
              <button type="button" className="btn btn-quiet" onClick={() => void autoFillCoordinates()} disabled={geocoding}>
                {geocoding ? 'Locating address…' : '📍 Auto-fill coordinates from address'}
              </button>
              {geoNote && <div className="muted" style={{ fontSize: 12, marginTop: 6 }}>{geoNote}</div>}
            </div>

            <Field label="Shop type" hint="Hardware sells bins and tools; Nursery sells worms and starters.">
              <select
                value={draft.shopType}
                onChange={(event) => setDraft({ ...draft, shopType: event.target.value as ShopType })}
              >
                <option value="Hardware">Hardware</option>
                <option value="Nursery">Nursery</option>
              </select>
            </Field>

            <Field label="Operating hours" hint="Leave blank if unknown.">
              <input
                value={draft.openingHours}
                onChange={(event) => setDraft({ ...draft, openingHours: event.target.value })}
                placeholder="Mon-Sat 08:30-17:30"
              />
            </Field>

            <label className="check">
              <input
                type="checkbox"
                checked={draft.isVerified}
                onChange={(event) => setDraft({ ...draft, isVerified: event.target.checked })}
              />
              <span>Verified — show this shop in the mobile app</span>
            </label>

            <footer className="modal-foot">
              <button type="button" className="btn btn-quiet" onClick={() => setEditing(null)}>
                Cancel
              </button>
              <button className="btn btn-primary" disabled={busy}>
                {busy ? 'Saving…' : 'Save shop'}
              </button>
            </footer>
          </form>
        </Modal>
      )}
    </>
  );
}
