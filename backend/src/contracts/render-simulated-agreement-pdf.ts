import { resolve } from 'node:path';
import { PDFDocument, PageSizes, StandardFonts, rgb } from 'pdf-lib';
import QRCode from 'qrcode';
import sharp from 'sharp';
import type { AgreementPreviewDto } from './dto/contract-draft.dto';
import { simulatedVerificationUrl } from './simulated-verification-origin';

export const simulatedAgreementPdfLimit = 1024 * 1024;
const fontFile = resolve(
  __dirname,
  '../../../assets/fonts/ibm_plex_sans_arabic/IBMPlexSansArabic-Regular.ttf',
);

export type ReservedSimulatedDocument = {
  id: string;
  snapshot: {
    version: number;
    propertyId: string;
    lessorId: string;
    tenantId: string;
    monthlyRentJod: string;
    startsOn: string;
    endsOn: string | null;
    agreementPreview: AgreementPreviewDto;
  };
  lessorSignedAt: string;
  tenantSignedAt: string;
};

function escapeText(text: string) {
  return text
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;');
}

function time(value: string) {
  return new Date(value).toISOString().replace('T', ' ').slice(0, 19) + ' UTC';
}

function leftToRight(value: string) {
  return '\u2066' + value + '\u2069';
}

function pageMarkup(document: ReservedSimulatedDocument, locale: 'en' | 'ar') {
  const { snapshot: s } = document;
  const arabic = locale === 'ar';
  const labels = arabic
    ? [
        'عقد إيجار موقّع · غير ملزم قانونيًا',
        'النسخة',
        'مرجع العقار',
        'المؤجر',
        'المستأجر',
        'الأجرة الشهرية',
        'تاريخ البدء',
        'تاريخ الانتهاء',
        'غير محدد',
        'توقيع المؤجر',
        'توقيع المستأجر',
        'امسح الرمز لمقارنة ملفك بنسخة أجرني الصادرة.',
      ]
    : [
        'Signed rental agreement · Not legally binding',
        'Version',
        'Property reference',
        'Landlord',
        'Tenant',
        'Monthly rent',
        'Start date',
        'End date',
        'Open ended',
        'Landlord signature',
        'Tenant signature',
        'Scan the QR to compare your PDF with the issued copy.',
      ];
  const [
    title,
    version,
    property,
    lessor,
    tenant,
    rent,
    start,
    end,
    open,
    lessorTime,
    tenantTime,
    note,
  ] = labels;
  const format = (value: string) =>
    escapeText(arabic ? leftToRight(value) : value);
  const field = (label: string, value: string) =>
    '<b>' + label + '</b>  ' + format(value);
  return [
    '<span size="xx-large" foreground="#145849"><b>' + title + '</b></span>',
    field(version, String(s.version)) +
      '     ' +
      field(rent, s.monthlyRentJod + ' JOD'),
    field(start, s.startsOn) +
      '     ' +
      (s.endsOn ? field(end, s.endsOn) : '<b>' + end + '</b>  ' + open),
    field(property, s.propertyId),
    field(lessor, s.lessorId),
    field(tenant, s.tenantId),
    '',
    ...s.agreementPreview.sections.flatMap((section) => [
      '<b>' + escapeText(section[locale].title) + '</b>',
      escapeText(section[locale].body),
      '',
    ]),
    field(lessorTime, time(document.lessorSignedAt)),
    field(tenantTime, time(document.tenantSignedAt)),
    escapeText(note),
  ].join('\n');
}

export function renderAgreementText(
  reserved: ReservedSimulatedDocument,
  language: 'en' | 'ar',
) {
  return sharp({
    text: {
      text: pageMarkup(reserved, language),
      font: 'IBM Plex Sans Arabic 12',
      fontfile: fontFile,
      width: 1050,
      dpi: 144,
      // Pango mirrors alignment for right-to-left paragraphs, so 'left' starts
      // English lines at the left edge and Arabic lines at the right edge.
      align: 'left',
      rgba: true,
    },
  })
    .png()
    .toBuffer();
}

export async function renderSimulatedAgreementPdf(
  reserved: ReservedSimulatedDocument,
  verificationBaseUrl?: string,
) {
  const pdf = await PDFDocument.create();
  pdf.setTitle('Ajerni rental agreement · Not legally binding');
  pdf.setCreator('Ajerni');
  const qr = await pdf.embedPng(
    await QRCode.toBuffer(
      simulatedVerificationUrl(reserved.id, verificationBaseUrl),
      {
        errorCorrectionLevel: 'M',
        width: 360,
        margin: 4,
      },
    ),
  );
  const footerFont = await pdf.embedFont(StandardFonts.Helvetica);
  for (const language of ['en', 'ar'] as const) {
    const image = await pdf.embedPng(
      await renderAgreementText(reserved, language),
    );
    const page = pdf.addPage(PageSizes.A4);
    const size = image.scaleToFit(page.getWidth() - 72, 670);
    page.drawImage(image, {
      ...size,
      x: language === 'ar' ? page.getWidth() - 36 - size.width : 36,
      y: page.getHeight() - 32 - size.height,
    });
    page.drawImage(qr, { x: 36, y: 22, width: 88, height: 88 });
    page.drawText(reserved.id, {
      x: 133,
      y: 62,
      size: 9,
      font: footerFont,
      color: rgb(0.18, 0.32, 0.29),
    });
  }
  const bytes = Buffer.from(await pdf.save());
  if (bytes.length > simulatedAgreementPdfLimit) {
    throw new Error('Rendered agreement PDF exceeds its size limit');
  }
  return bytes;
}
