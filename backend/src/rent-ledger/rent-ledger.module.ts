import { Module } from '@nestjs/common';
import { RentLedgerController } from './rent-ledger.controller';
import { RentLedgerService } from './rent-ledger.service';

@Module({ controllers: [RentLedgerController], providers: [RentLedgerService] })
export class RentLedgerModule {}
