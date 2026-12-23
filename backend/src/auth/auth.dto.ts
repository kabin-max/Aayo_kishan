import { IsOptional, IsString, IsUUID, Length, Matches, MaxLength } from 'class-validator';

class WithDevice {
  @IsString()
  @Length(8, 200)
  deviceId!: string;
}

export class RequestCodeBody extends WithDevice {
  @Matches(/^\+9779\d{9}$/, { message: 'phone must be +977 followed by 10 digits starting with 9' })
  phone!: string;

  /** From an earlier sign-in. A wrong one is ignored without telling the caller. */
  @IsOptional()
  @IsString()
  @MaxLength(200)
  deviceToken?: string | null;
}

export class VerifyCodeBody extends WithDevice {
  @IsUUID()
  challengeId!: string;

  @Matches(/^\d{6}$/, { message: 'code must be 6 digits' })
  code!: string;
}

export class RefreshBody {
  @IsString()
  @Length(20, 200)
  refreshToken!: string;
}
