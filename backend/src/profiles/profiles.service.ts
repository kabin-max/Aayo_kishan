import { Injectable } from '@nestjs/common';
import { ApiError } from '../common/errors.js';
import { Database } from '../database/database.js';
import type { CreateProfileBody, UpdateProfileBody } from './profiles.dto.js';

export interface Profile {
  id: string;
  role: string;
  fullName: string;
  phone: string;
  district: string;
  municipality: string;
  language: string;
}

interface ProfileRow extends Omit<Profile, 'fullName'> {
  full_name: string;
}

const COLUMNS = 'id, role, full_name, phone, district, municipality, language';

@Injectable()
export class ProfilesService {
  constructor(private readonly db: Database) {}

  async find(userId: string): Promise<Profile | null> {
    const [row] = await this.db.asUser(userId, (tx) =>
      tx.query<ProfileRow>(`select ${COLUMNS} from public.profiles where id = $1`, [userId]),
    );
    return row ? toProfile(row) : null;
  }

  async get(userId: string): Promise<Profile> {
    const profile = await this.find(userId);
    if (!profile) throw new ApiError('profile_required');
    return profile;
  }

  async create(userId: string, body: CreateProfileBody): Promise<Profile> {
    const [row] = await this.db.asUser(userId, (tx) =>
      tx.query<ProfileRow>(`select ${COLUMNS} from app.create_profile($1, $2, $3, $4, $5)`, [
        body.role,
        body.fullName,
        body.district,
        body.municipality,
        body.language,
      ]),
    );
    return toProfile(row!);
  }

  async update(userId: string, body: UpdateProfileBody): Promise<Profile> {
    if (Object.values(body).every((value) => value === undefined)) {
      throw new ApiError('validation_failed', 'Send at least one field to change');
    }
    const [row] = await this.db.asUser(userId, (tx) =>
      tx.query<ProfileRow>(
        `update public.profiles
            set full_name = coalesce($2, full_name),
                district = coalesce($3, district),
                municipality = coalesce($4, municipality),
                language = coalesce($5, language)
          where id = $1
          returning ${COLUMNS}`,
        [userId, body.fullName, body.district, body.municipality, body.language],
      ),
    );
    if (!row) throw new ApiError('profile_required');
    return toProfile(row);
  }
}

function toProfile(row: ProfileRow): Profile {
  return {
    id: row.id,
    role: row.role,
    fullName: row.full_name,
    phone: row.phone,
    district: row.district,
    municipality: row.municipality,
    language: row.language,
  };
}
