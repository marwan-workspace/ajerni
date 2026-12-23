import { RentalCopilotController } from './legal-copilot/rental-copilot.controller';
import { ValuationController } from './valuation/valuation.controller';
import { ConversationReportsModule } from './conversation-reports/conversation-reports.module';
import { Module } from '@nestjs/common';
import { ConfigModule } from '@nestjs/config';
import { SupabaseModule } from './supabase/supabase.module';
import { HealthModule } from './health/health.module';
import { ProfilesModule } from './profiles/profiles.module';
import { PropertiesModule } from './properties/properties.module';
import { OffersModule } from './offers/offers.module';
import { MessagingModule } from './messaging/messaging.module';
import { ViewingsModule } from './viewings/viewings.module';
import { ContractsModule } from './contracts/contracts.module';
import { NotificationsModule } from './notifications/notifications.module';
import { InspectionsModule } from './inspections/inspections.module';
import { ListingReportsModule } from './listing-reports/listing-reports.module';
import { MaintenanceModule } from './maintenance/maintenance.module';
import { RentLedgerModule } from './rent-ledger/rent-ledger.module';
import { SavedSearchesModule } from './saved-searches/saved-searches.module';
import { SimulatedCopilotController } from './legal-copilot/simulated-copilot.controller';

@Module({
  controllers: [
    SimulatedCopilotController,
    ValuationController,
    RentalCopilotController,
  ],
  imports: [
    ConversationReportsModule,
    ConfigModule.forRoot({ isGlobal: true }),
    SupabaseModule,
    HealthModule,
    ProfilesModule,
    PropertiesModule,
    OffersModule,
    MessagingModule,
    ViewingsModule,
    ContractsModule,
    NotificationsModule,
    InspectionsModule,
    ListingReportsModule,
    MaintenanceModule,
    RentLedgerModule,
    SavedSearchesModule,
  ],
})
export class AppModule {}
