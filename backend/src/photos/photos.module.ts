import { Module } from '@nestjs/common';
import { FarmerGuard } from './farmer.guard.js';
import { PhotosController } from './photos.controller.js';

@Module({ controllers: [PhotosController], providers: [FarmerGuard] })
export class PhotosModule {}
