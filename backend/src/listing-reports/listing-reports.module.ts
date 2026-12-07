import { Module } from '@nestjs/common';
import {
  ListingReportAppealModerationController,
  ListingReportAppealsController,
} from './listing-report-appeals.controller';
import { ListingReportAppealsService } from './listing-report-appeals.service';
import {
  ListingReportModerationController,
  ListingReportsController,
} from './listing-reports.controller';
import { ListingReportsService } from './listing-reports.service';

@Module({
  controllers: [
    ListingReportsController,
    ListingReportModerationController,
    ListingReportAppealsController,
    ListingReportAppealModerationController,
  ],
  providers: [ListingReportsService, ListingReportAppealsService],
})
export class ListingReportsModule {}
