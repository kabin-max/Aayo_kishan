import {
  IsDateString,
  IsIn,
  IsInt,
  IsNumber,
  IsOptional,
  IsString,
  IsUUID,
  Matches,
  Max,
  Min,
} from 'class-validator';
import { Amount, QueryNumber } from '../common/numbers.js';
import { PageQuery } from '../common/pagination.js';
import { ShortText } from '../common/validation.js';
import { PHOTO_KEY } from '../photos/photo.storage.js';

export class BrowseQuery extends PageQuery {
  @IsOptional()
  @ShortText(100)
  q?: string;

  @IsOptional()
  @IsIn(['leafy', 'root', 'fruiting', 'other'])
  category?: string;

  @IsOptional()
  @QueryNumber()
  @IsNumber()
  @Min(-90)
  @Max(90)
  lat?: number;

  @IsOptional()
  @QueryNumber()
  @IsNumber()
  @Min(-180)
  @Max(180)
  lng?: number;

  @IsOptional()
  @QueryNumber()
  @IsInt()
  @Min(1)
  @Max(500)
  radiusKm?: number;
}

export class CreateListingBody {
  @IsUUID()
  id!: string;

  @IsInt()
  @Min(1)
  @Max(2_147_483_647)
  produceTypeId!: number;

  @Amount()
  quantityKg!: number;

  @Amount()
  pricePerKg!: number;

  @IsString()
  @Matches(PHOTO_KEY, { message: 'photoKey must come from POST /v1/photos' })
  photoKey!: string;

  @ShortText(80)
  district!: string;

  @ShortText(80)
  municipality!: string;

  /** The position may be left out, for a farmer who does not share it. */
  @IsOptional()
  @IsNumber()
  @Min(-90)
  @Max(90)
  lat?: number | null;

  @IsOptional()
  @IsNumber()
  @Min(-180)
  @Max(180)
  lng?: number | null;

  @Matches(/^\d{4}-\d{2}-\d{2}$/, { message: 'availableUntil must be a date like 2026-12-31' })
  @IsDateString({ strict: true })
  availableUntil!: string;
}
