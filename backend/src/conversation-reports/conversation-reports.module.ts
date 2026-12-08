import { Module } from '@nestjs/common';
import { ConversationReportsController } from './conversation-reports.controller';
import { ConversationReportsService } from './conversation-reports.service';

@Module({
  controllers: [ConversationReportsController],
  providers: [ConversationReportsService],
})
export class ConversationReportsModule {}
