import { Module } from '@nestjs/common';
import { DeviceTokensController } from './device-tokens.controller.js';
import { Notifier } from './notifier.js';

@Module({ controllers: [DeviceTokensController], providers: [Notifier], exports: [Notifier] })
export class NotificationsModule {}
