import { type DynamicModule, Global, Module } from '@nestjs/common';
import { DevelopmentSmsSender, SMS_SENDER, type SmsSender } from '../auth/sms.js';
import { FirebasePushSender } from '../notifications/firebase.sender.js';
import { NoPushSender, PUSH_SENDER, type PushSender } from '../notifications/push.js';
import { LocalPhotoStorage, PHOTO_STORAGE, type PhotoStorage } from '../photos/photo.storage.js';
import { AppConfig } from './config.js';

/** Replacements for the outside services, for tests. */
export interface Adapters {
  sms?: SmsSender;
  push?: PushSender;
  photos?: PhotoStorage;
}

/** The one place that decides which SMS, push and photo service is used. */
@Global()
@Module({})
export class SettingsModule {
  static forRoot(config: AppConfig, adapters: Adapters): DynamicModule {
    const providers = [
      { provide: AppConfig, useValue: config },
      // Add the real SMS provider here once one is chosen.
      { provide: SMS_SENDER, useFactory: () => adapters.sms ?? new DevelopmentSmsSender(config) },
      {
        provide: PUSH_SENDER,
        useFactory: () =>
          adapters.push ?? (config.firebase ? new FirebasePushSender(config.firebase) : new NoPushSender()),
      },
      { provide: PHOTO_STORAGE, useFactory: () => adapters.photos ?? new LocalPhotoStorage(config) },
    ];
    return { module: SettingsModule, providers, exports: providers.map(({ provide }) => provide) };
  }
}
