import { type DynamicModule, Module } from '@nestjs/common';
import { ThrottlerModule } from '@nestjs/throttler';
import { AuthModule } from './auth/auth.module.js';
import { throttlerOptions } from './common/rate-limits.js';
import type { AppConfig } from './config/config.js';
import { type Adapters, SettingsModule } from './config/settings.module.js';
import { DatabaseModule } from './database/database.module.js';
import { EventsModule } from './events/events.module.js';
import { HealthModule } from './health/health.module.js';
import { ListingsModule } from './listings/listings.module.js';
import { NotificationsModule } from './notifications/notifications.module.js';
import { OrdersModule } from './orders/orders.module.js';
import { PhotosModule } from './photos/photos.module.js';
import { ProduceModule } from './produce/produce.module.js';
import { ProfilesModule } from './profiles/profiles.module.js';
import { ReportsModule } from './reports/reports.module.js';
import { ReviewsModule } from './reviews/reviews.module.js';

@Module({})
export class AppModule {
  static forRoot(config: AppConfig, adapters: Adapters): DynamicModule {
    return {
      module: AppModule,
      imports: [
        SettingsModule.forRoot(config, adapters),
        DatabaseModule,
        ThrottlerModule.forRoot(throttlerOptions),
        HealthModule,
        AuthModule,
        ProfilesModule,
        ProduceModule,
        PhotosModule,
        ListingsModule,
        OrdersModule,
        ReviewsModule,
        ReportsModule,
        NotificationsModule,
        EventsModule,
      ],
    };
  }
}
