import { Controller, Get, Module } from '@nestjs/common';
import type { SignedIn } from '../auth/access-tokens.js';
import { Me } from '../auth/auth.guard.js';
import { Database } from '../database/database.js';

interface ProduceTypeRow {
  id: number;
  name_ne: string;
  name_en: string;
  category: string;
  icon_url: string | null;
}

@Controller('v1/produce-types')
export class ProduceController {
  constructor(private readonly db: Database) {}

  @Get()
  async list(@Me() me: SignedIn) {
    const rows = await this.db.asUser(me.userId, (tx) =>
      tx.query<ProduceTypeRow>(
        'select id, name_ne, name_en, category, icon_url from public.produce_types order by id',
      ),
    );
    return {
      items: rows.map((row) => ({
        id: row.id,
        nameNe: row.name_ne,
        nameEn: row.name_en,
        category: row.category,
        iconUrl: row.icon_url,
      })),
    };
  }
}

@Module({ controllers: [ProduceController] })
export class ProduceModule {}
