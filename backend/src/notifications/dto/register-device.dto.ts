import { ApiProperty } from '@nestjs/swagger';
import { IsIn, IsNotEmpty, IsString, MaxLength } from 'class-validator';

export const DEVICE_PLATFORMS = ['ANDROID', 'IOS', 'WEB'] as const;
export type DevicePlatformName = (typeof DEVICE_PLATFORMS)[number];

export class RegisterDeviceDto {
  @ApiProperty({ description: 'Jeton FCM renvoyé par le SDK Firebase du téléphone', maxLength: 4096 })
  @IsString() @IsNotEmpty() @MaxLength(4096)
  token!: string;

  @ApiProperty({ enum: DEVICE_PLATFORMS }) @IsIn(DEVICE_PLATFORMS)
  platform!: DevicePlatformName;
}
