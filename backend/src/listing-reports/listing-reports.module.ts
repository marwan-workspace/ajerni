import { Module } from '@nestjs/common';
import {
  ListingReportModerationController,
  ListingReportsController,
} from './listing-reports.controller';
import { ListingReportsService } from './listing-reports.service';

@Module({
  controllers: [ListingReportsController, ListingReportModerationController],
  providers: [ListingReportsService],
})
export class ListingReportsModule {}
