// Summaries of the cited edition, independently phrased in each language.
// No answer text, source identifiers or URLs come from the caller or a model.
const code =
  'https://www.mol.gov.jo/ebv4.0/root_storage/ar/eb_list_page/%D9%82%D8%A7%D9%86%D9%88%D9%86_%D8%B1%D9%82%D9%85_43_%D9%84%D8%B3%D9%86%D8%A9_1976_%28%D8%A7%D9%84%D9%82%D8%A7%D9%86%D9%88%D9%86_%D8%A7%D9%84%D9%85%D8%AF%D9%86%D9%8A_%D9%84%D8%B3%D9%86%D8%A9_1976%29.pdf';
const municipality =
  'https://ammancity.gov.jo/ar/eservices/servicedocs/100.pdf';
export type Language = 'en' | 'ar';
interface Passage {
  id: string;
  page: number;
  article?: number;
  en: string;
  ar: string;
}
const sources = {
  payment: [
    {
      id: 'instalments',
      page: 145,
      article: 666,
      en: 'The parties may agree to pay rent in advance, defer it or divide it into instalments on specified dates.',
      ar: 'يجوز للطرفين الاتفاق على دفع الأجرة مقدماً أو تأجيلها أو تقسيطها في مواعيد محددة.',
    },
  ],
  start: [
    {
      id: 'term',
      page: 145,
      article: 669,
      en: 'The lease term begins on the agreed date. If the parties did not specify one, this article uses the date of the contract.',
      ar: 'تبدأ مدة الإيجار من التاريخ المتفق عليه، وإذا لم يُحدَّد فتبدأ من تاريخ العقد وفق هذه المادة.',
    },
  ],
  handover: [
    {
      id: 'delivery',
      page: 147,
      article: 677,
      en: 'The landlord must deliver the property and its accessories in a condition that allows the agreed use without obstruction.',
      ar: 'على المؤجر تسليم العقار وتوابعه بحالة تسمح بالانتفاع به للغرض المتفق عليه دون عائق.',
    },
  ],
  repairs: [
    {
      id: 'defects',
      page: 148,
      article: 681,
      en: 'The landlord must remedy a defect that interferes with the intended use. Further conditions apply to arranging repairs or recovering costs.',
      ar: 'على المؤجر إصلاح الخلل الذي يؤثر في الانتفاع المقصود. وتوجد شروط أخرى لإجراء الإصلاح أو استرداد تكلفته.',
    },
    {
      id: 'ordinary',
      page: 151,
      article: 695,
      en: 'For routine upkeep, the agreement or local custom may assign particular repairs to the tenant.',
      ar: 'في الصيانة المعتادة قد يحدد الاتفاق أو العرف إصلاحات تقع على عاتق المستأجر.',
    },
  ],
  care: [
    {
      id: 'care',
      page: 150,
      article: 692,
      en: 'The tenant must take reasonable care of the property. This article addresses damage caused by misuse or neglect.',
      ar: 'على المستأجر المحافظة على العقار بعناية الشخص المعتاد. وتتناول المادة الضرر الناجم عن التعدي أو التقصير.',
    },
  ],
  return: [
    {
      id: 'surrender',
      page: 152,
      article: 700,
      en: 'The general rule in this article is to return the property at the end of the lease in the condition in which it was received.',
      ar: 'القاعدة العامة في هذه المادة أن يرد المستأجر العقار عند انتهاء الإيجار بالحالة التي تسلّمه بها.',
    },
  ],
  sublet: [
    {
      id: 'sublease',
      page: 153,
      article: 703,
      en: 'This article requires the landlord’s permission for the tenant to rent out all or part of the property to someone else.',
      ar: 'تشترط هذه المادة إذن المؤجر حتى يؤجر المستأجر العقار كله أو بعضه لشخص آخر.',
    },
  ],
  portal: [
    {
      id: 'portal',
      page: 1,
      en: 'Greater Amman Municipality provides an online form with separate options for registering a lease or an addendum. The property section asks for village, basin, neighborhood and parcel numbers. Enter such details only on the official service.',
      ar: 'تتيح أمانة عمّان الكبرى نموذجاً إلكترونياً بخيارين لتسجيل عقد إيجار أو ملحق عقد. يتضمن قسم العقار أرقام القرية والحوض والحي والقطعة. أدخل هذه البيانات في الخدمة الرسمية فقط.',
    },
  ],
  registration: [
    {
      id: 'authority',
      page: 1,
      en: 'For lease registration in Greater Amman, a non-owner applicant must provide evidence of the right to lease or authorization. This covers one requirement only.',
      ar: 'عند تسجيل عقد الإيجار لدى أمانة عمّان، إذا لم يكن مقدم الطلب مالكاً فعليه إرفاق ما يثبت حقه في التأجير أو التفويض. هذا أحد المتطلبات فقط.',
    },
  ],
  addendum: [
    {
      id: 'annex',
      page: 1,
      en: 'Greater Amman requires an original lease that is registered and still in force to register an addendum. If absent from the archive, a certified copy of the original is needed.',
      ar: 'لتسجيل ملحق لدى أمانة عمّان يجب أن يكون العقد الأصلي مسجلاً وساري المفعول. وإذا لم يكن مؤرشفاً فيلزم إرفاق نسخة مصدقة منه.',
    },
  ],
  certificate: [
    {
      id: 'certificate',
      page: 1,
      en: 'The Greater Amman service describes downloading a registration certificate with a reference and QR code after payment. Ajerni’s own document QR cannot establish municipal registration.',
      ar: 'توضح خدمة أمانة عمّان إمكانية تنزيل شهادة التسجيل برقم مرجعي ورمز استجابة سريعة بعد الدفع. رمز وثيقة أجرني لا يثبت التسجيل لدى الأمانة.',
    },
  ],
} satisfies Record<string, Passage[]>;

export type Topic = keyof typeof sources;
export function passages(topic: Topic): readonly Passage[] {
  return sources[topic];
}
export function citation(p: Passage, language: Language) {
  const ar = language === 'ar';
  if (p.id === 'portal') {
    return {
      summary: p[language],
      reference: ar
        ? 'أمانة عمّان الكبرى · نموذج تسجيل عقد إيجار'
        : 'Greater Amman Municipality · Lease registration form',
      url: 'https://ammancity.gov.jo/ar/eservices/app_rnt1.aspx',
    };
  }
  const label = p.article
    ? ar
      ? 'القانون المدني الأردني 43 لسنة 1976 · نسخة 28 أبريل 2021 · المادة ' +
        p.article
      : 'Jordan Civil Code 43/1976 · 28 Apr 2021 copy · Article ' + p.article
    : ar
      ? 'أمانة عمّان الكبرى · تسجيل عقود الإيجار · بطاقة الخدمة 100'
      : 'Greater Amman Municipality · Lease registration · Service card 100';
  return {
    summary: p[language],
    reference: label + (ar ? ' · ص ' : ' · p. ') + p.page,
    url: (p.article ? code : municipality) + '#page=' + p.page,
  };
}

export const index = Object.values(sources)
  .flat()
  .map(({ id, en }) => ({ id, summary: en }));
