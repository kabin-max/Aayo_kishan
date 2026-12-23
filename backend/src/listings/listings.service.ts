import { Inject, Injectable } from '@nestjs/common';
import { ApiError } from '../common/errors.js';
import { type Page, type PageQuery, readCursor, rowsToFetch, toPage } from '../common/pagination.js';
import { Database } from '../database/database.js';
import { PHOTO_STORAGE, type PhotoStorage } from '../photos/photo.storage.js';
import type { BrowseQuery, CreateListingBody } from './listings.dto.js';

interface FeedRow {
  id: string;
  produce_type_id: number;
  name_ne: string;
  name_en: string;
  category: string;
  photo_key: string;
  quantity_remaining_kg: number;
  price_per_kg: number;
  district: string;
  municipality: string;
  distance_km: number | null;
  available_until: string;
  status: string;
  farmer_id: string;
  farmer_name: string;
  farmer_rating: number | null;
  farmer_review_count: number;
  created_at: string;
}

interface MyListingRow {
  id: string;
  produce_type_id: number;
  name_ne: string;
  name_en: string;
  photo_key: string;
  quantity_kg: number;
  quantity_remaining_kg: number;
  price_per_kg: number;
  available_until: string;
  status: string;
  pending_requests: number;
  created_at: string;
}

@Injectable()
export class ListingsService {
  constructor(
    private readonly db: Database,
    @Inject(PHOTO_STORAGE) private readonly photos: PhotoStorage,
  ) {}

  async browse(userId: string, query: BrowseQuery): Promise<Page<Listing>> {
    const before = readCursor(query.cursor);
    const rows = await this.db.asUser(userId, (tx) =>
      tx.query<FeedRow>('select * from app.browse_listings($1, $2, $3, $4, $5, $6, $7, $8)', [
        query.q,
        query.category,
        query.lat,
        query.lng,
        query.radiusKm,
        before.at,
        before.id,
        rowsToFetch(query),
      ]),
    );
    return toPage(rows, query.limit, this.toListing);
  }

  async mine(userId: string, query: PageQuery): Promise<Page<MyListing>> {
    const before = readCursor(query.cursor);
    const rows = await this.db.asUser(userId, (tx) =>
      tx.query<MyListingRow>('select * from app.my_listings($1, $2, $3)', [
        before.at,
        before.id,
        rowsToFetch(query),
      ]),
    );
    return toPage(rows, query.limit, this.toMyListing);
  }

  async get(userId: string, id: string): Promise<Listing> {
    const [row] = await this.db.asUser(userId, (tx) =>
      tx.query<FeedRow>('select * from app.get_listing($1)', [id]),
    );
    return this.toListing(row!); // The function raises not_found instead of returning nothing.
  }

  async create(userId: string, body: CreateListingBody): Promise<{ id: string }> {
    const uploaded = await this.photos.exists(body.photoKey);
    const [row] = await this.db.asUser(userId, async (tx) => {
      const created = await tx.query<{ id: string }>('select app.create_listing($1, $2, $3, $4, $5, $6, $7, $8, $9, $10) as id', [
        body.id,
        body.produceTypeId,
        body.quantityKg,
        body.pricePerKg,
        body.photoKey,
        body.district,
        body.municipality,
        body.lat,
        body.lng,
        body.availableUntil,
      ]);
      // Last, so that the database's own refusals keep their codes. Throwing undoes the listing.
      if (!uploaded) throw new ApiError('validation_failed', 'Upload the photo first');
      return created;
    });
    return { id: row!.id };
  }

  async close(userId: string, id: string): Promise<void> {
    await this.db.asUser(userId, (tx) => tx.query('select app.close_listing($1)', [id]));
  }

  // The fields are named one by one, so a new database column is never sent by accident.
  private readonly toListing = (row: FeedRow) => ({
    id: row.id,
    produceTypeId: row.produce_type_id,
    nameNe: row.name_ne,
    nameEn: row.name_en,
    category: row.category,
    photoUrl: this.photos.publicUrl(row.photo_key),
    quantityRemainingKg: row.quantity_remaining_kg,
    pricePerKg: row.price_per_kg,
    district: row.district,
    municipality: row.municipality,
    distanceKm: row.distance_km,
    availableUntil: row.available_until,
    status: row.status,
    farmerId: row.farmer_id,
    farmerName: row.farmer_name,
    farmerRating: row.farmer_rating,
    farmerReviewCount: row.farmer_review_count,
    createdAt: row.created_at,
  });

  private readonly toMyListing = (row: MyListingRow) => ({
    id: row.id,
    produceTypeId: row.produce_type_id,
    nameNe: row.name_ne,
    nameEn: row.name_en,
    photoUrl: this.photos.publicUrl(row.photo_key),
    quantityKg: row.quantity_kg,
    quantityRemainingKg: row.quantity_remaining_kg,
    pricePerKg: row.price_per_kg,
    availableUntil: row.available_until,
    status: row.status,
    pendingRequests: row.pending_requests,
    createdAt: row.created_at,
  });
}

export type Listing = ReturnType<ListingsService['toListing']>;
export type MyListing = ReturnType<ListingsService['toMyListing']>;
