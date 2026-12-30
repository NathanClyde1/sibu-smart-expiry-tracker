import { createClient, type User as SupabaseUser } from '@supabase/supabase-js';

export type Role = 'household' | 'admin';
export type DisposalMethod = 'recycle' | 'compost' | 'general' | 'special';

export interface User {
  id: string;
  email: string;
  role: Role;
  displayName: string;
}

export interface Centre {
  id: string;
  name: string;
  address: string;
  latitude: number;
  longitude: number;
  openingHours: string | null;
  acceptedMaterials: string[];
  notes: string | null;
  isVerified: boolean;
  createdAt: string;
  updatedAt: string;
}

export type ShopType = 'Hardware' | 'Nursery';

export interface Shop {
  id: string;
  name: string;
  address: string;
  latitude: number;
  longitude: number;
  shopType: ShopType;
  openingHours: string | null;
  isVerified: boolean;
  createdAt: string;
  updatedAt: string;
}

export interface ShopPayload {
  name: string;
  address: string;
  latitude: number;
  longitude: number;
  shopType: ShopType;
  openingHours: string | null;
  isVerified: boolean;
}

export interface Category {
  id: string;
  name: string;
  disposalMethod: DisposalMethod;
  description: string | null;
  sortOrder: number;
  createdAt: string;
  updatedAt: string;
}

export interface Stats {
  centres: number;
  verifiedCentres: number;
  categories: number;
  households: number;
}

export interface CentrePayload {
  name: string;
  address: string;
  latitude: number;
  longitude: number;
  openingHours: string | null;
  acceptedMaterials: string[];
  notes: string | null;
  isVerified: boolean;
}

export interface CategoryPayload {
  name: string;
  disposalMethod: DisposalMethod;
  description: string | null;
  sortOrder?: number;
}

export class ApiError extends Error {
  status: number;
  constructor(message: string, status: number) {
    super(message);
    this.status = status;
  }
}

/**
 * The admin console talks straight to Supabase. Row-level security is the
 * authorisation layer: public read on the directory tables, writes gated by
 * public.is_admin(). The publishable (anon) key only ever rides on top of
 * those policies - the service_role key must never ship in a client.
 *
 * Session note: supabase-js persists its session in localStorage so a page
 * reload stays signed in. That is a softer stance than the old Express stack
 * (httpOnly refresh cookie + in-memory access token), acceptable here because
 * the console holds no secrets beyond this directory and XSS is the only
 * exposure path. Keep third-party scripts out of index.html.
 */

// The publishable (anon) key is designed to ship inside clients — RLS grants
// only what the policies allow, and admin writes still require is_admin.
// Defaults match flutter_mobile_app/lib/core/config.dart; Vercel/local env
// vars can still override them.
const supabaseUrl =
  (import.meta.env.VITE_SUPABASE_URL as string | undefined) ||
  'https://ywyxdmsroaqmaqyoovgb.supabase.co';
const supabaseAnonKey =
  (import.meta.env.VITE_SUPABASE_ANON_KEY as string | undefined) ||
  'sb_publishable_c_BuMG5FzaImB-ATP3sFjg_W0DIKtUi';

if (!supabaseUrl || !supabaseAnonKey) {
  throw new Error(
    'Missing VITE_SUPABASE_URL / VITE_SUPABASE_ANON_KEY. Copy admin/.env.example to admin/.env and fill them in.',
  );
}

export const supabase = createClient(supabaseUrl, supabaseAnonKey);

let onSignedOut: (() => void) | null = null;

export function setSignedOutHandler(handler: () => void) {
  onSignedOut = handler;
}

supabase.auth.onAuthStateChange((_event, session) => {
  if (!session) onSignedOut?.();
});

function fail(error: { message: string; code?: string }, fallback: string): ApiError {
  if (error.code === '23505') {
    return new ApiError('A category with this name already exists', 409);
  }
  return new ApiError(error.message || fallback, 400);
}

async function requireAdmin() {
  const { data, error } = await supabase.rpc('is_admin');
  if (error) throw fail(error, 'Could not verify administrator status');
  if (!data) throw new ApiError('Administrator access required.', 403);
}

async function profileOf(authUser: SupabaseUser): Promise<User> {
  const [{ data: isAdmin }, { data: profile }] = await Promise.all([
    supabase.rpc('is_admin'),
    supabase.from('profiles').select('full_name').eq('id', authUser.id).maybeSingle(),
  ]);
  return {
    id: authUser.id,
    email: authUser.email ?? '',
    role: isAdmin ? 'admin' : 'household',
    displayName: profile?.full_name || authUser.email || 'Admin',
  };
}

export async function getSessionUser(): Promise<User | null> {
  const {
    data: { session },
  } = await supabase.auth.getSession();
  if (!session) return null;
  return profileOf(session.user);
}

export async function signIn(email: string, password: string): Promise<User> {
  const { data, error } = await supabase.auth.signInWithPassword({ email, password });
  if (error) throw new ApiError(error.message, 401);

  const user = await profileOf(data.user);
  if (user.role !== 'admin') {
    await supabase.auth.signOut();
    throw new ApiError(
      'That account is a household account. Only administrators can open this console.',
      403,
    );
  }
  return user;
}

export async function signOut(): Promise<void> {
  await supabase.auth.signOut();
}

/* ---------------------------------------------------------------- row mappers */

interface CentreRow {
  id: string;
  name: string;
  address: string;
  latitude: number;
  longitude: number;
  operating_hours: string | null;
  accepted_materials: string[];
  notes: string | null;
  is_verified: boolean;
  created_at: string;
  updated_at: string;
}

interface ShopRow {
  id: string;
  name: string;
  address: string;
  latitude: number;
  longitude: number;
  shop_type: ShopType;
  operating_hours: string | null;
  is_verified: boolean;
  created_at: string;
  updated_at: string;
}

interface CategoryRow {
  id: string;
  name: string;
  disposal_method: DisposalMethod;
  description: string | null;
  sort_order: number;
  created_at: string;
  updated_at: string;
}

function toCentre(row: CentreRow): Centre {
  return {
    id: row.id,
    name: row.name,
    address: row.address,
    latitude: row.latitude,
    longitude: row.longitude,
    openingHours: row.operating_hours,
    acceptedMaterials: row.accepted_materials ?? [],
    notes: row.notes,
    isVerified: row.is_verified,
    createdAt: row.created_at,
    updatedAt: row.updated_at,
  };
}

function toShop(row: ShopRow): Shop {
  return {
    id: row.id,
    name: row.name,
    address: row.address,
    latitude: row.latitude,
    longitude: row.longitude,
    shopType: row.shop_type,
    openingHours: row.operating_hours,
    isVerified: row.is_verified,
    createdAt: row.created_at,
    updatedAt: row.updated_at,
  };
}

function toCategory(row: CategoryRow): Category {
  return {
    id: row.id,
    name: row.name,
    disposalMethod: row.disposal_method,
    description: row.description,
    sortOrder: row.sort_order,
    createdAt: row.created_at,
    updatedAt: row.updated_at,
  };
}

function centrePatch(payload: Partial<CentrePayload>) {
  const patch: Record<string, unknown> = {};
  if (payload.name !== undefined) patch.name = payload.name;
  if (payload.address !== undefined) patch.address = payload.address;
  if (payload.latitude !== undefined) patch.latitude = payload.latitude;
  if (payload.longitude !== undefined) patch.longitude = payload.longitude;
  if (payload.openingHours !== undefined) patch.operating_hours = payload.openingHours;
  if (payload.acceptedMaterials !== undefined) patch.accepted_materials = payload.acceptedMaterials;
  if (payload.notes !== undefined) patch.notes = payload.notes;
  if (payload.isVerified !== undefined) patch.is_verified = payload.isVerified;
  return patch;
}

function shopPatch(payload: Partial<ShopPayload>) {
  const patch: Record<string, unknown> = {};
  if (payload.name !== undefined) patch.name = payload.name;
  if (payload.address !== undefined) patch.address = payload.address;
  if (payload.latitude !== undefined) patch.latitude = payload.latitude;
  if (payload.longitude !== undefined) patch.longitude = payload.longitude;
  if (payload.shopType !== undefined) patch.shop_type = payload.shopType;
  if (payload.openingHours !== undefined) patch.operating_hours = payload.openingHours;
  if (payload.isVerified !== undefined) patch.is_verified = payload.isVerified;
  return patch;
}

/* ------------------------------------------------------------------ centres */

export async function listCentres(): Promise<Centre[]> {
  await requireAdmin();
  const { data, error } = await supabase
    .from('recycling_centers')
    .select('*')
    .order('name');
  if (error) throw fail(error, 'Could not load centres');
  return (data as CentreRow[]).map(toCentre);
}

export async function createCentre(payload: CentrePayload): Promise<void> {
  await requireAdmin();
  const { error } = await supabase.from('recycling_centers').insert(centrePatch(payload));
  if (error) throw fail(error, 'Could not save centre');
}

export async function updateCentre(id: string, patch: Partial<CentrePayload>): Promise<void> {
  await requireAdmin();
  const { error } = await supabase.from('recycling_centers').update(centrePatch(patch)).eq('id', id);
  if (error) throw fail(error, 'Could not update centre');
}

export async function deleteCentre(id: string): Promise<void> {
  await requireAdmin();
  const { error } = await supabase.from('recycling_centers').delete().eq('id', id);
  if (error) throw fail(error, 'Could not delete centre');
}

/* --------------------------------------------------------------------- shops */

export async function listShops(): Promise<Shop[]> {
  await requireAdmin();
  const { data, error } = await supabase
    .from('composting_shops')
    .select('*')
    .order('shop_type')
    .order('name');
  if (error) throw fail(error, 'Could not load shops');
  return (data as ShopRow[]).map(toShop);
}

export async function createShop(payload: ShopPayload): Promise<void> {
  await requireAdmin();
  const { error } = await supabase.from('composting_shops').insert(shopPatch(payload));
  if (error) throw fail(error, 'Could not save shop');
}

export async function updateShop(id: string, patch: Partial<ShopPayload>): Promise<void> {
  await requireAdmin();
  const { error } = await supabase.from('composting_shops').update(shopPatch(patch)).eq('id', id);
  if (error) throw fail(error, 'Could not update shop');
}

export async function deleteShop(id: string): Promise<void> {
  await requireAdmin();
  const { error } = await supabase.from('composting_shops').delete().eq('id', id);
  if (error) throw fail(error, 'Could not delete shop');
}

/* -------------------------------------------------------------- categories */

export async function listCategories(): Promise<Category[]> {
  await requireAdmin();
  const { data, error } = await supabase
    .from('item_categories')
    .select('*')
    .order('sort_order')
    .order('name');
  if (error) throw fail(error, 'Could not load categories');
  return (data as CategoryRow[]).map(toCategory);
}

export async function createCategory(payload: CategoryPayload): Promise<void> {
  await requireAdmin();

  let sortOrder = payload.sortOrder;
  if (sortOrder === undefined) {
    const { data } = await supabase
      .from('item_categories')
      .select('sort_order')
      .order('sort_order', { ascending: false })
      .limit(1)
      .maybeSingle();
    sortOrder = (data?.sort_order ?? 0) + 10;
  }

  const { error } = await supabase
    .from('item_categories')
    .insert({
      name: payload.name,
      disposal_method: payload.disposalMethod,
      description: payload.description,
      sort_order: sortOrder,
    });
  if (error) throw fail(error, 'Could not save category');
}

export async function updateCategory(id: string, patch: Partial<CategoryPayload>): Promise<void> {
  await requireAdmin();
  const update: Record<string, unknown> = {};
  if (patch.name !== undefined) update.name = patch.name;
  if (patch.disposalMethod !== undefined) update.disposal_method = patch.disposalMethod;
  if (patch.description !== undefined) update.description = patch.description;
  if (patch.sortOrder !== undefined) update.sort_order = patch.sortOrder;
  const { error } = await supabase.from('item_categories').update(update).eq('id', id);
  if (error) throw fail(error, 'Could not update category');
}

export async function deleteCategory(id: string): Promise<void> {
  await requireAdmin();
  const { error } = await supabase.from('item_categories').delete().eq('id', id);
  if (error) throw fail(error, 'Could not delete category');
}

/* -------------------------------------------------------------------- stats */

export async function getStats(): Promise<Stats> {
  await requireAdmin();
  const [centres, verified, categories, households] = await Promise.all([
    supabase.from('recycling_centers').select('*', { count: 'exact', head: true }),
    supabase.from('recycling_centers').select('*', { count: 'exact', head: true }).eq('is_verified', true),
    supabase.from('item_categories').select('*', { count: 'exact', head: true }),
    supabase.from('profiles').select('*', { count: 'exact', head: true }),
  ]);
  for (const result of [centres, verified, categories, households]) {
    if (result.error) throw fail(result.error, 'Could not load stats');
  }
  return {
    centres: centres.count ?? 0,
    verifiedCentres: verified.count ?? 0,
    categories: categories.count ?? 0,
    households: households.count ?? 0,
  };
}


/**
 * Free address-to-coordinate lookup via OpenStreetMap Nominatim (no API key).
 * Appends Sibu/Sarawak context when omitted, and falls back to a simpler
 * street query if a lot/unit number confuses the search.
 */
export async function geocodeAddress(
  address: string,
): Promise<{ latitude: string; longitude: string; displayName: string }> {
  const clean = address.trim();
  if (clean.length < 4) throw new Error('Type the address first so we can locate it.');

  const withSibu = /sibu/i.test(clean) ? clean : `${clean}, Sibu, Sarawak`;
  const simplified = clean
    .replace(/^(no\.?\s*[\w-]+,\s*|lot\s*[\w-]+,\s*)/i, '')
    .replace(/\d{5}/, '')
    .trim();
  const fallback = /sibu/i.test(simplified) ? simplified : `${simplified}, Sibu, Sarawak`;

  const queries = Array.from(new Set([withSibu, fallback]));
  for (const q of queries) {
    const params = new URLSearchParams({ format: 'json', limit: '1', countrycodes: 'my', q });
    const res = await fetch(`https://nominatim.openstreetmap.org/search?${params.toString()}`);
    if (!res.ok) {
      throw new Error('Map lookup service unavailable right now. Try again or enter coordinates manually.');
    }
    const results = (await res.json()) as Array<{ lat: string; lon: string; display_name: string }>;
    if (results.length > 0) {
      return {
        latitude: Number(results[0].lat).toFixed(6),
        longitude: Number(results[0].lon).toFixed(6),
        displayName: results[0].display_name,
      };
    }
  }
  throw new Error(
    'Could not find that exact address on OpenStreetMap. Try a nearby main road + Sibu, or enter coordinates manually.',
  );
}
