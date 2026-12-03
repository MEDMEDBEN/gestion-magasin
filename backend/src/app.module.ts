import { Module } from '@nestjs/common';
import { ConfigModule } from '@nestjs/config';
import { APP_GUARD } from '@nestjs/core';
import { ThrottlerGuard, ThrottlerModule } from '@nestjs/throttler';
import { FreshAccessGuard } from './common/fresh-access.guard';
import { AppController } from './app.controller';

import { AuthModule } from './auth/auth.module';
import { intFromEnv, validateEnv } from './common/env';
import { JwtAccessGuard } from './common/jwt-access.guard';
import { RolesGuard } from './common/roles.guard';
import { PrismaModule } from './prisma/prisma.module';
import { LocationsModule } from './locations/locations.module';
import { ProductsModule } from './products/products.module';
import { ConfreresModule } from './confreres/confreres.module';
import { CustomersModule } from './customers/customers.module';
import { PurchasesModule } from './purchases/purchases.module';
import { ReceptionsModule } from './receptions/receptions.module';
import { MessagingModule } from './messaging/messaging.module';
import { NotificationsModule } from './notifications/notifications.module';
import { ProblemsModule } from './problems/problems.module';
import { ReplenishmentModule } from './replenishment/replenishment.module';
import { ImportsModule } from './imports/imports.module';
import { ReportsModule } from './reports/reports.module';
import { AuditModule } from './audit/audit.module';
import { InventoryModule } from './inventory/inventory.module';
import { PlanningModule } from './planning/planning.module';
import { TransfersModule } from './transfers/transfers.module';
import { SuppliersModule } from './suppliers/suppliers.module';
import { SalesModule } from './sales/sales.module';
import { StorageModule } from './storage/storage.module';
import { SettingsModule } from './settings/settings.module';
import { SiteModule } from './site/site.module';
import { SyncModule } from './sync/sync.module';
import { UsersModule } from './users/users.module';

@Module({
  imports: [
    // `validate` : refus de démarrer sur une configuration dangereuse
    // (clé JWT d'exemple ou trop courte, limite non numérique…).
    ConfigModule.forRoot({
      isGlobal: true,
      envFilePath: ['.env'],
      validate: validateEnv,
    }),
    // Limite globale anti-brute-force, PAR IP réelle (voir `configureApp`).
    // /auth/login, /auth/refresh et /auth/change-password sont bridés plus
    // sévèrement au niveau du controller.
    ThrottlerModule.forRoot([
      { ttl: 60_000, limit: () => intFromEnv('API_RATE_LIMIT', 120) },
    ]),
    PrismaModule,
    AuthModule,
    UsersModule,
    StorageModule,
    SalesModule,
    SuppliersModule,
    PurchasesModule,
    ReceptionsModule,
    TransfersModule,
    InventoryModule,
    PlanningModule,
    AuditModule,
    CustomersModule,
    ConfreresModule,
    ProductsModule,
    LocationsModule,
    ReplenishmentModule,
    ReportsModule,
    ImportsModule,
    MessagingModule,
    NotificationsModule,
    ProblemsModule,
    SyncModule,
    SettingsModule,
    SiteModule,
  ],
  controllers: [AppController],
  providers: [
    // Ordre significatif : on limite le débit, puis on authentifie, puis on autorise.
    // Les guards sont globaux pour qu'aucune route ne puisse être exposée par oubli.
    { provide: APP_GUARD, useClass: ThrottlerGuard },
    { provide: APP_GUARD, useClass: JwtAccessGuard },
    { provide: APP_GUARD, useClass: RolesGuard },
    // Toute écriture relit compte, session et droits EN BASE (jamais le token seul).
    { provide: APP_GUARD, useClass: FreshAccessGuard },
  ],
})
export class AppModule {}
