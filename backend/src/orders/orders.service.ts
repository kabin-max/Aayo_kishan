import { Inject, Injectable } from '@nestjs/common';
import { type Page, type PageQuery, readCursor, rowsToFetch, toPage } from '../common/pagination.js';
import { Database, type Queryable } from '../database/database.js';
import { Notifier } from '../notifications/notifier.js';
import { PHOTO_STORAGE, type PhotoStorage } from '../photos/photo.storage.js';

interface OrderRow {
  id: string;
  listing_id: string;
  status: string;
  produce_type_id: number;
  name_ne: string;
  name_en: string;
  photo_key: string;
  quantity_kg: number;
  price_per_kg: number;
  subtotal: number;
  service_fee: number;
  total: number;
  expires_at: string;
  created_at: string;
  updated_at: string;
  counterpart_id: string;
  counterpart_name: string;
  counterpart_municipality: string;
  counterpart_district: string;
  pickup_municipality: string;
  pickup_district: string;
  reviewed: boolean;
  contact_phone: string | null;
  contact_lat: number | null;
  contact_lng: number | null;
}

const ACTIONS = {
  accept: { sql: 'select app.accept_order($1)', event: 'accepted' },
  decline: { sql: 'select app.decline_order($1)', event: 'declined' },
  cancel: { sql: 'select app.cancel_order($1)', event: 'cancelled' },
  complete: { sql: 'select app.complete_order($1)', event: 'completed' },
} as const;

export type OrderAction = keyof typeof ACTIONS;

/** The database decides, row by row, whether the caller may see the contact. */
const withContact = (source: string) => `
  select o.*, c.phone as contact_phone, c.lat as contact_lat, c.lng as contact_lng
    from ${source} o
    left join lateral app.get_order_contact(o.id) c on true
   order by o.created_at desc, o.id desc`;

const GET_ORDER = withContact('app.get_order($1)');
const MY_ORDERS = withContact('app.my_orders($1, $2, $3)');

@Injectable()
export class OrdersService {
  constructor(
    private readonly db: Database,
    private readonly notifier: Notifier,
    @Inject(PHOTO_STORAGE) private readonly photos: PhotoStorage,
  ) {}

  async request(userId: string, id: string, listingId: string, quantityKg: number): Promise<Order> {
    const { order, isNew } = await this.db.asUser(userId, async (tx) => {
      await tx.query('select app.request_order($1, $2, $3)', [id, listingId, quantityKg]);
      // A repeated request returns the order made before. Do not tell the farmer again.
      const [made] = await tx.query<{ now: boolean }>(
        'select created_at = now()::timestamptz(3) as now from app.get_order($1)',
        [id],
      );
      return { order: await this.read(tx, id), isNew: made!.now };
    });
    if (isNew) this.notifier.orderChanged(id, 'requested');
    return order;
  }

  async act(userId: string, id: string, action: OrderAction): Promise<Order> {
    const { sql, event } = ACTIONS[action];
    const order = await this.db.asUser(userId, async (tx) => {
      await tx.query(sql, [id]);
      return this.read(tx, id);
    });
    this.notifier.orderChanged(id, event);
    return order;
  }

  get(userId: string, id: string): Promise<Order> {
    return this.db.asUser(userId, (tx) => this.read(tx, id));
  }

  async list(userId: string, query: PageQuery): Promise<Page<Order>> {
    const before = readCursor(query.cursor);
    const rows = await this.db.asUser(userId, (tx) =>
      tx.query<OrderRow>(MY_ORDERS, [before.at, before.id, rowsToFetch(query)]),
    );
    return toPage(rows, query.limit, this.toOrder);
  }

  private async read(tx: Queryable, id: string): Promise<Order> {
    const [row] = await tx.query<OrderRow>(GET_ORDER, [id]);
    return this.toOrder(row!); // The function raises not_found instead of returning nothing.
  }

  private readonly toOrder = (row: OrderRow) => ({
    id: row.id,
    listingId: row.listing_id,
    status: row.status,
    produceTypeId: row.produce_type_id,
    nameNe: row.name_ne,
    nameEn: row.name_en,
    photoUrl: this.photos.publicUrl(row.photo_key),
    quantityKg: row.quantity_kg,
    pricePerKg: row.price_per_kg,
    subtotal: row.subtotal,
    serviceFee: row.service_fee,
    total: row.total,
    expiresAt: row.expires_at,
    createdAt: row.created_at,
    updatedAt: row.updated_at,
    counterpart: {
      id: row.counterpart_id,
      name: row.counterpart_name,
      municipality: row.counterpart_municipality,
      district: row.counterpart_district,
    },
    pickup: { municipality: row.pickup_municipality, district: row.pickup_district },
    contact:
      row.contact_phone === null
        ? null
        : { phone: row.contact_phone, lat: row.contact_lat, lng: row.contact_lng },
    reviewed: row.reviewed,
  });
}

export type Order = ReturnType<OrdersService['toOrder']>;
