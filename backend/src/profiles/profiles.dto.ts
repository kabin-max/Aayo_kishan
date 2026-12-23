import { IsIn } from 'class-validator';
import { IfSent, ShortText } from '../common/validation.js';

export class CreateProfileBody {
  @IsIn(['farmer', 'consumer'])
  role!: string;

  @ShortText(80)
  fullName!: string;

  @ShortText(80)
  district!: string;

  @ShortText(80)
  municipality!: string;

  @IsIn(['ne', 'en'])
  language!: string;
}

export class UpdateProfileBody {
  @IfSent()
  @ShortText(80)
  fullName?: string;

  @IfSent()
  @ShortText(80)
  district?: string;

  @IfSent()
  @ShortText(80)
  municipality?: string;

  @IfSent()
  @IsIn(['ne', 'en'])
  language?: string;
}
