import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import {
  IsOptional,
  IsString,
  IsUUID,
  Matches,
  MaxLength,
} from 'class-validator';
import { PageLimitDto } from '../http/paging.dto';

export class OpenConversationDto {
  @ApiProperty({ format: 'uuid' })
  @IsUUID()
  propertyId!: string;
}

export class SendMessageDto {
  @ApiProperty({ maxLength: 4000 })
  @IsString()
  @MaxLength(4000)
  @Matches(/\S/)
  body!: string;
}

export class MessagesQueryDto extends PageLimitDto {
  @ApiPropertyOptional({
    type: String,
    description: 'Cursor from the preceding page',
  })
  @IsOptional()
  @Matches(/^[1-9]\d{0,18}$/)
  cursor?: string;
}

export class ConversationContactDto {
  @ApiProperty()
  name!: string;
  @ApiProperty({
    type: String,
    nullable: true,
    description: 'Changes with every new picture. Null without one.',
  })
  avatarUrl!: string | null;
}

export class ConversationDto {
  @ApiProperty({ format: 'uuid' })
  id!: string;
  @ApiProperty({ format: 'uuid' })
  propertyId!: string;
  @ApiProperty({ format: 'uuid' })
  inquirerId!: string;
  @ApiProperty({ format: 'uuid' })
  ownerId!: string;
  @ApiProperty({ format: 'date-time' })
  createdAt!: string;
  @ApiProperty({
    type: ConversationContactDto,
    description: 'The other person in the conversation',
  })
  contact!: ConversationContactDto;
}

export class MessageDto {
  @ApiProperty({ format: 'uuid' })
  id!: string;
  @ApiProperty({ format: 'uuid' })
  senderId!: string;
  @ApiProperty()
  body!: string;
  @ApiProperty({ format: 'date-time' })
  createdAt!: string;
}

export class ConversationPageDto {
  @ApiProperty({ type: [ConversationDto] })
  items!: ConversationDto[];
  @ApiProperty({ type: String, nullable: true })
  nextCursor!: string | null;
}

export class MessagePageDto {
  @ApiProperty({ type: [MessageDto] })
  items!: MessageDto[];
  @ApiProperty({ type: String, nullable: true })
  nextCursor!: string | null;
}
