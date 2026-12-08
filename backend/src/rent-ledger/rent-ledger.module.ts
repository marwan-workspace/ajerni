import { Module } from '@nestjs/common';
import { DepositLedgerController } from './deposit-ledger.controller';
import { DepositLedgerService } from './deposit-ledger.service';
import { RentLedgerController } from './rent-ledger.controller';
import { RentLedgerService } from './rent-ledger.service';

@Module({
  controllers: [RentLedgerController, DepositLedgerController],
  providers: [RentLedgerService, DepositLedgerService],
})
export class RentLedgerModule {}
